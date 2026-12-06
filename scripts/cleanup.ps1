# OpsPilot Cleanup Script
# Usage: .\scripts\cleanup.ps1
# Optional flags:
#   -KeepData    : Keep PVCs (databases, Kafka logs)
#   -KeepArgo    : Keep Argo CD installed

param(
    [switch]$KeepData,
    [switch]$KeepArgo
)

$ErrorActionPreference = "Continue"

Write-Host "OpsPilot Cleanup Starting..." -ForegroundColor Cyan

if ($KeepData) { Write-Host "   Mode: Keep PVCs (data preserved)" -ForegroundColor Yellow }
if ($KeepArgo) { Write-Host "   Mode: Keep Argo CD installed" -ForegroundColor Yellow }

Write-Host "`n[1/6] Removing Argo CD Application..." -ForegroundColor Yellow
kubectl delete application opspilot-app -n argocd --ignore-not-found
kubectl delete deployment opspilot-app-app --ignore-not-found

Write-Host "`n[2/6] Uninstalling Helm releases..." -ForegroundColor Yellow
$releases = @(
    "opspilot-app",
    "infisical-operator",
    "infisical",
    "opspilot-kafka",
    "opspilot-rabbitmq",
    "opspilot-db"
)
foreach ($r in $releases) {
    Write-Host "   -> $r"
    helm uninstall $r --ignore-not-found 2>$null
}

if (-not $KeepData) {
    Write-Host "`n[3/6] Deleting persistent volume claims..." -ForegroundColor Yellow
    $pvcs = kubectl get pvc -o jsonpath="{.items[*].metadata.name}"
    if ($pvcs) {
        foreach ($pvc in $pvcs -split ' ') {
            Write-Host "   -> $pvc"
            kubectl delete pvc $pvc --ignore-not-found
        }
    } else {
        Write-Host "   (no PVCs found)"
    }
} else {
    Write-Host "`n[3/6] Skipping PVC deletion (KeepData enabled)" -ForegroundColor DarkGray
}

Write-Host "`n[4/6] Deleting bootstrap-created secrets..." -ForegroundColor Yellow
$secrets = @(
    "infisical-secrets",
    "infisical-machine-identity",
    "opspilot-secrets"
)
foreach ($s in $secrets) {
    kubectl delete secret $s --ignore-not-found 2>$null
    Write-Host "   -> $s"
}

if (-not $KeepArgo) {
    Write-Host "`n[5/6] Uninstalling Argo CD..." -ForegroundColor Yellow
    kubectl delete namespace argocd --ignore-not-found
} else {
    Write-Host "`n[5/6] Skipping Argo CD removal (KeepArgo enabled)" -ForegroundColor DarkGray
}

Write-Host "`n[6/6] Verifying remaining resources in 'default' namespace..." -ForegroundColor Yellow
$remaining = kubectl get all -n default --no-headers 2>$null
if ($remaining) {
    Write-Host "`n[WARN] Still running:" -ForegroundColor Yellow
    $remaining
    Write-Host "`nIf any of these are leftovers, delete them manually with:"
    Write-Host "   kubectl delete <resource> <name> -n default" -ForegroundColor DarkGray
} else {
    Write-Host "   [OK] Default namespace is empty"
}

Write-Host "`nCleanup complete!" -ForegroundColor Green
Write-Host ""
Write-Host "To rebuild from scratch:" -ForegroundColor Cyan
Write-Host "   .\scripts\bootstrap.ps1"