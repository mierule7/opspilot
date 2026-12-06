# OpsPilot Bootstrap Script
# Usage: .\scripts\bootstrap.ps1

$ErrorActionPreference = "Stop"

Write-Host "OpsPilot Bootstrap Starting..." -ForegroundColor Cyan

# ---- 1. Prerequisite checks ----
Write-Host "`n[1/8] Checking prerequisites..." -ForegroundColor Yellow
$required = @("docker", "kubectl", "helm", "git")
foreach ($cmd in $required) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
        Write-Error "Missing: $cmd. Install it first."
        exit 1
    }
    Write-Host "  [OK] $cmd"
}

if (-not (kubectl config current-context 2>$null | Select-String "docker-desktop")) {
    Write-Error "kubectl is not pointed at docker-desktop. Enable K8s in Docker Desktop."
    exit 1
}
Write-Host "  [OK] Kubernetes context: docker-desktop"

# ---- 2. Add Helm repos ----
Write-Host "`n[2/8] Adding Helm repositories..." -ForegroundColor Yellow
helm repo add bitnami https://charts.bitnami.com/bitnami --force-update
helm repo add infisical-helm-charts 'https://dl.cloudsmith.io/public/infisical/helm-charts/helm/charts/' --force-update
helm repo update

# ---- 3. Install PostgreSQL ----
Write-Host "`n[3/8] Installing PostgreSQL..." -ForegroundColor Yellow
helm upgrade --install opspilot-db bitnami/postgresql `
  --set auth.username=opspilot_user `
  --set auth.password=opspilot_password `
  --set auth.database=opspilot_db `
  --wait

# ---- 4. Install RabbitMQ + Kafka ----
Write-Host "`n[4/8] Installing RabbitMQ + Kafka..." -ForegroundColor Yellow
helm upgrade --install opspilot-rabbitmq bitnami/rabbitmq `
  --set auth.username=opspilot `
  --set auth.password=opspilot123 `
  --set replicaCount=1 `
  --set image.registry=docker.io `
  --set image.repository=bitnamilegacy/rabbitmq `
  --set global.security.allowInsecureImages=true `
  --wait

helm upgrade --install opspilot-kafka bitnami/kafka `
  --set controller.replicaCount=1 `
  --set broker.replicaCount=1 `
  --set kraft.enabled=true `
  --set zookeeper.enabled=false `
  --set listeners.client.protocol=PLAINTEXT `
  --set image.registry=docker.io `
  --set image.repository=bitnamilegacy/kafka `
  --wait

# ---- 5. Install Infisical + Operator ----
Write-Host "`n[5/8] Installing Infisical..." -ForegroundColor Yellow
$infKey = -join ((1..32) | ForEach-Object { '{0:x}' -f (Get-Random -Max 16) })
$infAuth = -join ((1..32) | ForEach-Object { '{0:x}' -f (Get-Random -Max 16) })
kubectl create secret generic infisical-secrets `
  --from-literal=ENCRYPTION_KEY=$infKey `
  --from-literal=AUTH_SECRET=$infAuth `
  --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install infisical infisical-helm-charts/infisical-standalone `
  --set postgresql.enabled=true `
  --wait

helm upgrade --install infisical-operator infisical-helm-charts/secrets-operator `
  --wait

# ---- 6. Argo CD ----
Write-Host "`n[6/8] Installing Argo CD..." -ForegroundColor Yellow
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
Write-Host "  Waiting for Argo CD to be ready (this takes about 60s)..."
kubectl wait --for=condition=available --timeout=180s deployment/argocd-server -n argocd

# ---- 7. App via Argo CD ----
Write-Host "`n[7/8] Deploying OpsPilot app..." -ForegroundColor Yellow
Write-Host "  Apply the Argo CD Application manually (see step 8)"

# ---- 8. Post-bootstrap setup ----
Write-Host "`n[8/8] Running post-bootstrap setup..." -ForegroundColor Yellow

Write-Host "`n  Infisical Setup (manual - one-time)" -ForegroundColor Cyan
Write-Host "  ----------------------------------------"
Write-Host "  Run this in a separate terminal:"
Write-Host "    kubectl port-forward svc/infisical-infisical-standalone-infisical 8082:8080" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  Then in your browser at http://localhost:8082:"
Write-Host "    1. Create admin account"
Write-Host "    2. Create project: opspilot-app"
Write-Host "    3. Add secrets under Development:"
Write-Host "         JWT_SECRET                  = any random string"
Write-Host "         SPRING_DATASOURCE_USERNAME  = opspilot_user"
Write-Host "         SPRING_DATASOURCE_PASSWORD  = opspilot_password"
Write-Host "    4. Create Machine Identity 'k8s-operator' (Universal Auth)"
Write-Host "    5. Attach identity to the project with Viewer role"
Write-Host "    6. Copy Client ID + Client Secret"
Write-Host ""

$clientId = Read-Host "  Enter Infisical Client ID (or press Enter to skip)"
if ($clientId) {
    $clientSecret = Read-Host "  Enter Infisical Client Secret" -AsSecureString
    $clientSecretPlain = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($clientSecret)
    )

    kubectl create secret generic infisical-machine-identity `
        --from-literal=clientId="$clientId" `
        --from-literal=clientSecret="$clientSecretPlain" `
        --dry-run=client -o yaml | kubectl apply -f -

    Write-Host "  [OK] infisical-machine-identity secret created" -ForegroundColor Green
} else {
    Write-Host "  [SKIP] You must create the identity secret manually before the app will start." -ForegroundColor Yellow
}

Write-Host "`n  Deploying Argo CD Application..." -ForegroundColor Cyan
$argocdAppManifest = @"
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: opspilot-app
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/mierule7/opspilot.git
    targetRevision: main
    path: helm/opspilot-app
  destination:
    server: https://kubernetes.default.svc
    namespace: default
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
"@
$argocdAppManifest | kubectl apply -f -
Write-Host "  [OK] Argo CD Application created" -ForegroundColor Green

Write-Host "`n  Waiting for opspilot-app to be ready (up to 3 min)..." -ForegroundColor Cyan
$timeout = 180
$elapsed = 0
$ready = $false
while ($elapsed -lt $timeout) {
    $appPod = kubectl get pods -l app=opspilot-app -o jsonpath="{.items[0].status.phase}" 2>$null
    if ($appPod -eq "Running") {
        $ready = $true
        break
    }
    Start-Sleep -Seconds 5
    $elapsed += 5
    Write-Host "    ... still waiting ($elapsed s)" -ForegroundColor DarkGray
}

if ($ready) {
    Write-Host "  [OK] opspilot-app is running" -ForegroundColor Green
} else {
    Write-Host "  [WARN] App not ready after ${timeout}s. Check with:" -ForegroundColor Yellow
    Write-Host "     kubectl get pods -l app=opspilot-app" -ForegroundColor DarkGray
    Write-Host "     kubectl get infisicalstaticsecret" -ForegroundColor DarkGray
}

Write-Host "`nBootstrap complete!" -ForegroundColor Green
Write-Host "`n  Quick access commands:" -ForegroundColor Cyan
Write-Host "    App (after port-forward):    kubectl port-forward svc/opspilot-app-service 9090:80"
Write-Host "                                 http://localhost:9090/login"
Write-Host "    Argo CD UI:                  kubectl port-forward svc/argocd-server -n argocd 8081:443"
Write-Host "    Infisical UI:                kubectl port-forward svc/infisical-infisical-standalone-infisical 8082:8080"
Write-Host ""
Write-Host "  To tear everything down:"
Write-Host "    .\scripts\cleanup.ps1"