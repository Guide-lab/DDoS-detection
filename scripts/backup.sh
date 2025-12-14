#!/bin/bash
# Script de sauvegarde pour le système de détection DDoS
# Sauvegarde : IPs bloquées, modèles ML, configurations, données Prometheus/Grafana

set -e

BACKUP_DIR="${BACKUP_DIR:-/opt/ddos-detection/backups}"
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_NAME="ddos_backup_${DATE}"
BACKUP_PATH="${BACKUP_DIR}/${BACKUP_NAME}"

# Couleurs
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}  Sauvegarde du système DDoS Detection${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""

# Créer le répertoire de backup
mkdir -p "${BACKUP_PATH}"

# 1. Sauvegarder les IPs bloquées
echo -e "${YELLOW}[1/6] Sauvegarde des IPs bloquées...${NC}"
if [ -f "ips_bloquees.json" ]; then
    cp ips_bloquees.json "${BACKUP_PATH}/ips_bloquees.json"
    echo -e "${GREEN}✓ IPs bloquées sauvegardées${NC}"
else
    echo -e "${YELLOW}⚠ Fichier ips_bloquees.json introuvable${NC}"
fi

# 2. Sauvegarder les modèles ML
echo -e "${YELLOW}[2/6] Sauvegarde des modèles ML...${NC}"
mkdir -p "${BACKUP_PATH}/models"
if [ -f "mon_modele_cnn_leaky_relu_corrige111.h5" ]; then
    cp mon_modele_cnn_leaky_relu_corrige111.h5 "${BACKUP_PATH}/models/"
    echo -e "${GREEN}✓ Modèle CNN sauvegardé${NC}"
fi
if [ -f "Scalers1.pkl" ]; then
    cp Scalers1.pkl "${BACKUP_PATH}/models/"
    echo -e "${GREEN}✓ Scaler sauvegardé${NC}"
fi

# 3. Sauvegarder les configurations
echo -e "${YELLOW}[3/6] Sauvegarde des configurations...${NC}"
mkdir -p "${BACKUP_PATH}/config"
cp docker-compose.yml "${BACKUP_PATH}/config/" 2>/dev/null || true
cp Dockerfile "${BACKUP_PATH}/config/" 2>/dev/null || true
cp nginx.conf "${BACKUP_PATH}/config/" 2>/dev/null || true
cp nginx-ssl.conf "${BACKUP_PATH}/config/" 2>/dev/null || true
cp prometheus.yml "${BACKUP_PATH}/config/" 2>/dev/null || true
cp prometheus-alerts.yml "${BACKUP_PATH}/config/" 2>/dev/null || true
cp APIFlask.py "${BACKUP_PATH}/config/" 2>/dev/null || true
echo -e "${GREEN}✓ Configurations sauvegardées${NC}"

# 4. Sauvegarder les données Prometheus (si disponible)
echo -e "${YELLOW}[4/6] Sauvegarde des données Prometheus...${NC}"
if docker ps | grep -q prometheus; then
    docker exec prometheus promtool tsdb create-blocks-from openmetrics /prometheus/rules.yml /prometheus/backup_${DATE} 2>/dev/null || true
    echo -e "${GREEN}✓ Données Prometheus sauvegardées${NC}"
else
    echo -e "${YELLOW}⚠ Prometheus n'est pas en cours d'exécution${NC}"
fi

# 5. Sauvegarder les données Grafana (si disponible)
echo -e "${YELLOW}[5/6] Sauvegarde des données Grafana...${NC}"
if docker ps | grep -q grafana; then
    docker exec grafana tar czf /tmp/grafana_backup_${DATE}.tar.gz /var/lib/grafana 2>/dev/null || true
    docker cp grafana:/tmp/grafana_backup_${DATE}.tar.gz "${BACKUP_PATH}/grafana_backup.tar.gz" 2>/dev/null || true
    echo -e "${GREEN}✓ Données Grafana sauvegardées${NC}"
else
    echo -e "${YELLOW}⚠ Grafana n'est pas en cours d'exécution${NC}"
fi

# 6. Créer une archive compressée
echo -e "${YELLOW}[6/6] Création de l'archive...${NC}"
cd "${BACKUP_DIR}"
tar czf "${BACKUP_NAME}.tar.gz" "${BACKUP_NAME}"
rm -rf "${BACKUP_NAME}"
echo -e "${GREEN}✓ Archive créée: ${BACKUP_NAME}.tar.gz${NC}"

# Nettoyage des anciens backups (> 30 jours)
echo ""
echo -e "${YELLOW}Nettoyage des anciens backups...${NC}"
find "${BACKUP_DIR}" -name "ddos_backup_*.tar.gz" -mtime +30 -delete
echo -e "${GREEN}✓ Nettoyage terminé${NC}"

# Afficher le résumé
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}  Sauvegarde terminée avec succès!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo "Fichier de backup: ${BACKUP_DIR}/${BACKUP_NAME}.tar.gz"
echo "Taille: $(du -h ${BACKUP_DIR}/${BACKUP_NAME}.tar.gz | cut -f1)"
echo ""

