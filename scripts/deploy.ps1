# Script de déploiement PowerShell pour Windows
# Système de Détection DDoS avec CNN

param(
    [Parameter(Mandatory=$false)]
    [ValidateSet("dev", "prod")]
    [string]$Environment = "dev",
    
    [Parameter(Mandatory=$false)]
    [switch]$Rebuild,
    
    [Parameter(Mandatory=$false)]
    [switch]$Clean
)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Déploiement DDoS Detection System" -ForegroundColor Cyan
Write-Host "  Environnement: $Environment" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Vérifier que Docker est en cours d'exécution
Write-Host "[1/6] Vérification de Docker..." -ForegroundColor Yellow
try {
    docker version | Out-Null
    Write-Host "✓ Docker est disponible" -ForegroundColor Green
} catch {
    Write-Host "✗ Docker n'est pas disponible. Veuillez démarrer Docker Desktop." -ForegroundColor Red
    exit 1
}

# Nettoyage si demandé
if ($Clean) {
    Write-Host "[2/6] Nettoyage des conteneurs et images..." -ForegroundColor Yellow
    docker compose down -v
    docker system prune -af --volumes
    Write-Host "✓ Nettoyage terminé" -ForegroundColor Green
} else {
    Write-Host "[2/6] Arrêt des conteneurs existants..." -ForegroundColor Yellow
    docker compose down
    Write-Host "✓ Conteneurs arrêtés" -ForegroundColor Green
}

# Vérifier les fichiers nécessaires
Write-Host "[3/6] Vérification des fichiers nécessaires..." -ForegroundColor Yellow
$requiredFiles = @(
    "Dockerfile",
    "docker-compose.yml",
    "APIFlask.py",
    "requirements.txt",
    "mon_modele_cnn_leaky_relu_corrige111.h5",
    "nginx.conf",
    "prometheus.yml"
)

$missingFiles = @()
foreach ($file in $requiredFiles) {
    if (-not (Test-Path $file)) {
        $missingFiles += $file
    }
}

if ($missingFiles.Count -gt 0) {
    Write-Host "✗ Fichiers manquants:" -ForegroundColor Red
    $missingFiles | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}
Write-Host "✓ Tous les fichiers sont présents" -ForegroundColor Green

# Build des images
Write-Host "[4/6] Construction des images Docker..." -ForegroundColor Yellow
if ($Rebuild) {
    docker compose build --no-cache
} else {
    docker compose build
}

if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ Erreur lors de la construction" -ForegroundColor Red
    exit 1
}
Write-Host "✓ Images construites avec succès" -ForegroundColor Green

# Démarrage des services
Write-Host "[5/6] Démarrage des services..." -ForegroundColor Yellow
if ($Environment -eq "prod") {
    docker compose --profile prod up -d
    Write-Host "✓ Services de production démarrés:" -ForegroundColor Green
    Write-Host "  - API: http://localhost" -ForegroundColor Cyan
    Write-Host "  - Prometheus: http://localhost:9090" -ForegroundColor Cyan
    Write-Host "  - Grafana: http://localhost:3000 (admin/admin)" -ForegroundColor Cyan
} else {
    docker compose up -d
    Write-Host "✓ Services de développement démarrés:" -ForegroundColor Green
    Write-Host "  - API: http://localhost:8088" -ForegroundColor Cyan
}

# Attendre que les services soient prêts
Write-Host "[6/6] Attente du démarrage des services..." -ForegroundColor Yellow
Start-Sleep -Seconds 10

# Vérification de santé
Write-Host ""
Write-Host "Vérification de santé des services..." -ForegroundColor Yellow
$maxRetries = 30
$retryCount = 0
$allHealthy = $false

while ($retryCount -lt $maxRetries -and -not $allHealthy) {
    Start-Sleep -Seconds 2
    $retryCount++
    
    try {
        if ($Environment -eq "prod") {
            $response = Invoke-WebRequest -Uri "http://localhost/health" -TimeoutSec 5 -UseBasicParsing
        } else {
            $response = Invoke-WebRequest -Uri "http://localhost:8088/" -TimeoutSec 5 -UseBasicParsing
        }
        
        if ($response.StatusCode -eq 200) {
            $allHealthy = $true
            Write-Host "✓ Services opérationnels" -ForegroundColor Green
        }
    } catch {
        Write-Host "." -NoNewline -ForegroundColor Gray
    }
}

if (-not $allHealthy) {
    Write-Host ""
    Write-Host "⚠ Les services peuvent ne pas être complètement prêts" -ForegroundColor Yellow
    Write-Host "  Vérifiez les logs avec: docker compose logs" -ForegroundColor Yellow
} else {
    Write-Host ""
}

# Afficher les logs
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Déploiement terminé!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Commandes utiles:" -ForegroundColor Yellow
Write-Host "  Voir les logs: docker compose logs -f" -ForegroundColor White
Write-Host "  Arrêter: docker compose down" -ForegroundColor White
Write-Host "  Redémarrer: docker compose restart" -ForegroundColor White
Write-Host ""

