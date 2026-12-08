#!/usr/bin/env bash
# OpsPilot Bootstrap Script
# Usage: ./scripts/bootstrap.sh

set -euo pipefail

CYAN='\033[0;36m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
DARKGRAY='\033[1;30m'
NC='\033[0m'

log()   { echo -e "${CYAN}$1${NC}"; }
warn()  { echo -e "${YELLOW}$1${NC}"; }
ok()    { echo -e "${GREEN}$1${NC}"; }
dim()   { echo -e "${DARKGRAY}$1${NC}"; }

log "OpsPilot Bootstrap Starting..."

echo ""
warn "[1/8] Checking prerequisites..."
for cmd in docker kubectl helm git openssl; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Missing: $cmd. Install it first." >&2
        exit 1
    fi
    ok "  [OK] $cmd"
done

if ! kubectl config current-context 2>/dev/null | grep -q "docker-desktop"; then
    echo "kubectl is not pointed at docker-desktop. Enable K8s in Docker Desktop." >&2
    exit 1
fi
ok "  [OK] Kubernetes context: docker-desktop"

echo ""
warn "[2/8] Adding Helm repositories..."
helm repo add bitnami https://charts.bitnami.com/bitnami --force-update
helm repo add infisical-helm-charts 'https://dl.cloudsmith.io/public/infisical/helm-charts/helm/charts/' --force-update
helm repo update

echo ""
warn "[3/8] Installing PostgreSQL..."
helm upgrade --install opspilot-db bitnami/postgresql \
  --set auth.username=opspilot_user \
  --set auth.password=opspilot_password \
  --set auth.database=opspilot_db \
  --wait

echo ""
warn "[4/8] Installing RabbitMQ + Kafka..."
helm upgrade --install opspilot-rabbitmq bitnami/rabbitmq \
  --set auth.username=opspilot \
  --set auth.password=opspilot123 \
  --set replicaCount=1 \
  --set image.registry=docker.io \
  --set image.repository=bitnamilegacy/rabbitmq \
  --set global.security.allowInsecureImages=true \
  --wait

helm upgrade --install opspilot-kafka bitnami/kafka \
  --set controller.replicaCount=1 \
  --set broker.replicaCount=1 \
  --set kraft.enabled=true \
  --set zookeeper.enabled=false \
  --set listeners.client.protocol=PLAINTEXT \
  --set image.registry=docker.io \
  --set image.repository=bitnamilegacy/kafka \
  --wait

echo ""
warn "[5/8] Installing Infisical Operator (Cloud)..."
helm upgrade --install infisical-operator infisical-helm-charts/secrets-operator --wait

echo ""
warn "[6/8] Installing Argo CD..."
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
echo "  Waiting for Argo CD to be ready (this takes about 60s)..."
kubectl wait --for=condition=available --timeout=180s deployment/argocd-server -n argocd

echo ""
warn "[7/8] Preparing OpsPilot app deployment..."

echo ""
warn "[8/8] Running post-bootstrap setup..."

log ""
log "  Infisical Cloud Setup (manual - one-time)"
log "  ----------------------------------------"
echo "  1. Go to https://app.infisical.com and log in."
echo "  2. Create a project called 'opspilot-app'."
echo "  3. Add secrets under Development: JWT_SECRET, SPRING_DATASOURCE_USERNAME, SPRING_DATASOURCE_PASSWORD"
echo "  4. Go to Access Control -> Machine Identities -> Create Identity (Universal Auth)."
echo "  5. Attach to project with Viewer role, copy Client ID + Secret."
echo "  6. Find your Project Slug in the browser URL."
echo ""

read -r -p "  Enter Infisical Client ID (or press Enter to skip): " CLIENT_ID
if [ -n "${CLIENT_ID:-}" ]; then
    read -r -s -p "  Enter Infisical Client Secret: " CLIENT_SECRET
    echo ""
    kubectl create secret generic infisical-machine-identity \
        --from-literal=clientId="$CLIENT_ID" \
        --from-literal=clientSecret="$CLIENT_SECRET" \
        --dry-run=client -o yaml | kubectl apply -f -
    ok "  [OK] infisical-machine-identity secret created"
    
    read -r -p "  Enter Infisical Cloud Project Slug: " PROJECT_SLUG
    warn "  You must manually update helm/opspilot-app/templates/infisical-static-secret.yaml"
    warn "  with projectSlug: '$PROJECT_SLUG', then commit and push to Git."
else
    warn "  [SKIP] You must create the identity secret manually before the app will start."
fi

log ""
log "  Deploying Argo CD Application..."
kubectl apply -f - <<'EOF'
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
EOF
ok "  [OK] Argo CD Application created"

echo ""
ok "Bootstrap complete!"
warn ""
warn "  IMPORTANT NEXT STEP:"
echo "  Update helm/opspilot-app/templates/infisical-static-secret.yaml with your cloud projectSlug,"
echo "  commit, push, and Argo CD will sync the app."
echo ""
log "  Quick access commands:"
echo "    App:     kubectl port-forward svc/opspilot-app-service 9090:80 -> http://localhost:9090/login"
echo "    Argo CD: kubectl port-forward svc/argocd-server -n argocd 8081:443"
echo ""
echo "  To tear everything down:"
echo "    ./scripts/cleanup.sh"