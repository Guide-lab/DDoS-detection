# Script de déploiement production avancé pour Windows
# Inclut SSL, alertes, monitoring, sauvegardes

param(
    [Parameter(Mandatory=$false)]
    [switch]$SetupSSL,
    
    [Parameter(Mandatory=$false)]
    [string]$Domain = "localhost",
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipBackup
)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Déploiement Production Avancé" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Vérifier les prérequis
Write-Host "[1/7] Vérification des prérequis..." -ForegroundColor Yellow

# Vérifier Docker
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host "✗ Docker n'est pas installé" -ForegroundColor Red
    exit 1
}

# Vérifier les fichiers nécessaires
$requiredFiles = @(
    "Dockerfile",
    "docker-compose.yml",
    "APIFlask.py",
    "nginx-ssl.conf",
    "prometheus.yml",
    "prometheus-alerts.yml"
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
Write-Host "✓ Prérequis vérifiés" -ForegroundColor Green

# Sauvegarde avant déploiement
if (-not $SkipBackup) {
    Write-Host "[2/7] Sauvegarde avant déploiement..." -ForegroundColor Yellow
    if (Test-Path "scripts\backup.ps1") {
        & "scripts\backup.ps1"
        Write-Host "✓ Sauvegarde effectuée" -ForegroundColor Green
    } else {
        Write-Host "⚠ Script de backup introuvable" -ForegroundColor Yellow
    }
} else {
    Write-Host "[2/7] Sauvegarde ignorée (--SkipBackup)" -ForegroundColor Yellow
}

# Configuration SSL
if ($SetupSSL) {
    Write-Host "[3/7] Configuration SSL..." -ForegroundColor Yellow
    if ($Domain -eq "localhost") {
        Write-Host "Génération d'un certificat auto-signé..." -ForegroundColor Yellow
        New-Item -ItemType Directory -Force -Path "ssl" | Out-Null
        
        # Générer certificat auto-signé avec OpenSSL
        if (Get-Command openssl -ErrorAction SilentlyContinue) {
            openssl req -x509 -nodes -days 365 -newkey rsa:2048 `
                -keyout ssl\key.pem `
                -out ssl\cert.pem `
                -subj "/CN=localhost"
            Write-Host "✓ Certificat auto-signé généré" -ForegroundColor Green
        } else {
            Write-Host "⚠ OpenSSL non disponible, certificat SSL ignoré" -ForegroundColor Yellow
        }
    } else {
        Write-Host "⚠ Configuration Let's Encrypt nécessite un serveur Linux" -ForegroundColor Yellow
        Write-Host "  Utilisez scripts/setup-ssl.sh sur Linux" -ForegroundColor Yellow
    }
} else {
    Write-Host "[3/7] Configuration SSL ignorée" -ForegroundColor Yellow
}

# Arrêter les services existants
Write-Host "[4/7] Arrêt des services existants..." -ForegroundColor Yellow
docker compose --profile prod down
Write-Host "✓ Services arrêtés" -ForegroundColor Green

# Build des images
Write-Host "[5/7] Construction des images..." -ForegroundColor Yellow
docker compose --profile prod build --no-cache
if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ Erreur lors de la construction" -ForegroundColor Red
    exit 1
}
Write-Host "✓ Images construites" -ForegroundColor Green

# Démarrage des services
Write-Host "[6/7] Démarrage des services..." -ForegroundColor Yellow
docker compose --profile prod up -d
Write-Host "✓ Services démarrés" -ForegroundColor Green

# Attendre le démarrage
Write-Host "[7/7] Attente du démarrage complet..." -ForegroundColor Yellow
Start-Sleep -Seconds 15

# Vérification de santé
Write-Host ""
Write-Host "Vérification de santé..." -ForegroundColor Yellow
$maxRetries = 30
$retryCount = 0
$allHealthy = $false

while ($retryCount -lt $maxRetries -and -not $allHealthy) {
    Start-Sleep -Seconds 2
    $retryCount++
    
    try {
        $response = Invoke-WebRequest -Uri "http://localhost/health" -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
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
    Write-Host "⚠ Vérifiez les logs: docker compose --profile prod logs" -ForegroundColor Yellow
}

# Résumé
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Déploiement Production Avancé Terminé" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Services disponibles:" -ForegroundColor Yellow
Write-Host "  - API: http://localhost" -ForegroundColor Cyan
Write-Host "  - Prometheus: http://localhost:9090" -ForegroundColor Cyan
Write-Host "  - Grafana: http://localhost:3000 (admin/admin)" -ForegroundColor Cyan
Write-Host ""
Write-Host "Commandes utiles:" -ForegroundColor Yellow
Write-Host "  Logs: docker compose --profile prod logs -f" -ForegroundColor White
Write-Host "  Health: .\scripts\health-check.sh" -ForegroundColor White
Write-Host "  Backup: .\scripts\backup.ps1" -ForegroundColor White
Write-Host ""

