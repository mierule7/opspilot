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

# ---- 5. Install Infisical Operator (Cloud) ----
Write-Host "`n[5/8] Installing Infisical Operator..." -ForegroundColor Yellow
# We only install the operator now, not the standalone server!
helm upgrade --install infisical-operator infisical-helm-charts/secrets-operator --wait

# ---- 6. Argo CD ----
Write-Host "`n[6/8] Installing Argo CD..." -ForegroundColor Yellow
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
Write-Host "  Waiting for Argo CD to be ready (this takes about 60s)..."
kubectl wait --for=condition=available --timeout=180s deployment/argocd-server -n argocd

# ---- 7. App via Argo CD ----
Write-Host "`n[7/8] Preparing OpsPilot app deployment..."

# ---- 8. Post-bootstrap setup ----
Write-Host "`n[8/8] Running post-bootstrap setup..." -ForegroundColor Yellow

Write-Host "`n  Infisical Cloud Setup (manual - one-time)" -ForegroundColor Cyan
Write-Host "  ----------------------------------------"
Write-Host "  1. Go to https://app.infisical.com and log in."
Write-Host "  2. Create a project called 'opspilot-app'."
Write-Host "  3. Add these secrets under the Development environment:"
Write-Host "       JWT_SECRET                  = any random string"
Write-Host "       SPRING_DATASOURCE_USERNAME  = opspilot_user"
Write-Host "       SPRING_DATASOURCE_PASSWORD  = opspilot_password"
Write-Host "  4. Go to Access Control -> Machine Identities -> Create Identity."
Write-Host "       Name: k8s-operator | Auth Method: Universal Auth"
Write-Host "  5. Attach the identity to the 'opspilot-app' project with Viewer role."
Write-Host "  6. Copy the Client ID + Client Secret."
Write-Host "  7. Find your Project Slug in the browser URL (e.g., app.infisical.com/project/<slug>/secrets)."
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
    
    $projectSlug = Read-Host "  Enter Infisical Cloud Project Slug"
    
    # We need to inject the slug into the Argo CD manifest dynamically
    # This is a bit of a hack to avoid editing files on the fly
    $yamlPatch = @"
- op: replace
  path: /spec/sources/0/projectSlug
  value: "$projectSlug"
"@
    Write-Host "  You must update helm/opspilot-app/templates/infisical-static-secret.yaml manually with projectSlug: '$projectSlug'"
    Write-Host "  Then commit and push to Git."
    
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

Write-Host "`nBootstrap complete!" -ForegroundColor Green
Write-Host "`n  IMPORTANT NEXT STEP:" -ForegroundColor Yellow
Write-Host "  Update helm/opspilot-app/templates/infisical-static-secret.yaml with your cloud projectSlug,"
Write-Host "  commit, push, and Argo CD will sync the app."
Write-Host ""
Write-Host "  Quick access commands:" -ForegroundColor Cyan
Write-Host "    App:     kubectl port-forward svc/opspilot-app-service 9090:80 -> http://localhost:9090/login"
Write-Host "    Argo CD: kubectl port-forward svc/argocd-server -n argocd 8081:443"
Write-Host ""
Write-Host "  To tear everything down:"
Write-Host "    .\scripts\cleanup.ps1"