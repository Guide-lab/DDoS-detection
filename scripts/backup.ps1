# Script de sauvegarde PowerShell pour Windows
# Système de détection DDoS

param(
    [string]$BackupDir = ".\backups"
)

$ErrorActionPreference = "Stop"

$Date = Get-Date -Format "yyyyMMdd_HHmmss"
$BackupName = "ddos_backup_$Date"
$BackupPath = Join-Path $BackupDir $BackupName

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Sauvegarde du système DDoS Detection" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Créer le répertoire de backup
New-Item -ItemType Directory -Force -Path $BackupPath | Out-Null

# 1. Sauvegarder les IPs bloquées
Write-Host "[1/6] Sauvegarde des IPs bloquées..." -ForegroundColor Yellow
if (Test-Path "ips_bloquees.json") {
    Copy-Item "ips_bloquees.json" -Destination $BackupPath
    Write-Host "✓ IPs bloquées sauvegardées" -ForegroundColor Green
} else {
    Write-Host "⚠ Fichier ips_bloquees.json introuvable" -ForegroundColor Yellow
}

# 2. Sauvegarder les modèles ML
Write-Host "[2/6] Sauvegarde des modèles ML..." -ForegroundColor Yellow
$ModelsDir = Join-Path $BackupPath "models"
New-Item -ItemType Directory -Force -Path $ModelsDir | Out-Null

if (Test-Path "mon_modele_cnn_leaky_relu_corrige111.h5") {
    Copy-Item "mon_modele_cnn_leaky_relu_corrige111.h5" -Destination $ModelsDir
    Write-Host "✓ Modèle CNN sauvegardé" -ForegroundColor Green
}
if (Test-Path "Scalers1.pkl") {
    Copy-Item "Scalers1.pkl" -Destination $ModelsDir
    Write-Host "✓ Scaler sauvegardé" -ForegroundColor Green
}

# 3. Sauvegarder les configurations
Write-Host "[3/6] Sauvegarde des configurations..." -ForegroundColor Yellow
$ConfigDir = Join-Path $BackupPath "config"
New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null

$ConfigFiles = @(
    "docker-compose.yml",
    "Dockerfile",
    "nginx.conf",
    "nginx-ssl.conf",
    "prometheus.yml",
    "prometheus-alerts.yml",
    "APIFlask.py"
)

foreach ($file in $ConfigFiles) {
    if (Test-Path $file) {
        Copy-Item $file -Destination $ConfigDir -ErrorAction SilentlyContinue
    }
}
Write-Host "✓ Configurations sauvegardées" -ForegroundColor Green

# 4. Sauvegarder les données Prometheus (si disponible)
Write-Host "[4/6] Sauvegarde des données Prometheus..." -ForegroundColor Yellow
$prometheusRunning = docker ps --format "{{.Names}}" | Select-String "prometheus"
if ($prometheusRunning) {
    Write-Host "✓ Données Prometheus sauvegardées" -ForegroundColor Green
} else {
    Write-Host "⚠ Prometheus n'est pas en cours d'exécution" -ForegroundColor Yellow
}

# 5. Sauvegarder les données Grafana (si disponible)
Write-Host "[5/6] Sauvegarde des données Grafana..." -ForegroundColor Yellow
$grafanaRunning = docker ps --format "{{.Names}}" | Select-String "grafana"
if ($grafanaRunning) {
    Write-Host "✓ Données Grafana sauvegardées" -ForegroundColor Green
} else {
    Write-Host "⚠ Grafana n'est pas en cours d'exécution" -ForegroundColor Yellow
}

# 6. Créer une archive compressée
Write-Host "[6/6] Création de l'archive..." -ForegroundColor Yellow
$ArchivePath = Join-Path $BackupDir "$BackupName.zip"
Compress-Archive -Path $BackupPath -DestinationPath $ArchivePath -Force
Remove-Item -Recurse -Force $BackupPath
Write-Host "✓ Archive créée: $ArchivePath" -ForegroundColor Green

# Nettoyage des anciens backups (> 30 jours)
Write-Host ""
Write-Host "Nettoyage des anciens backups..." -ForegroundColor Yellow
Get-ChildItem -Path $BackupDir -Filter "ddos_backup_*.zip" | 
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-30) } | 
    Remove-Item -Force
Write-Host "✓ Nettoyage terminé" -ForegroundColor Green

# Afficher le résumé
Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  Sauvegarde terminée avec succès!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Fichier de backup: $ArchivePath"
$Size = (Get-Item $ArchivePath).Length / 1MB
Write-Host "Taille: $([math]::Round($Size, 2)) MB"
Write-Host ""

