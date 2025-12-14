#!/bin/bash
# Script de déploiement production avancé pour Linux
# Inclut SSL, alertes, monitoring, sauvegardes

set -e

SETUP_SSL=false
DOMAIN="localhost"
SKIP_BACKUP=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --setup-ssl)
            SETUP_SSL=true
            shift
            ;;
        --domain)
            DOMAIN="$2"
            shift 2
            ;;
        --skip-backup)
            SKIP_BACKUP=true
            shift
            ;;
        *)
            echo "Usage: $0 [--setup-ssl] [--domain DOMAIN] [--skip-backup]"
            exit 1
            ;;
    esac
done

# Couleurs
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

echo "========================================"
echo -e "${CYAN}  Déploiement Production Avancé${NC}"
echo "========================================"
echo ""

# Vérifier les prérequis
echo -e "${YELLOW}[1/7] Vérification des prérequis...${NC}"

if ! command -v docker &> /dev/null; then
    echo -e "${RED}✗ Docker n'est pas installé${NC}"
    exit 1
fi

# Vérifier les fichiers nécessaires
REQUIRED_FILES=(
    "Dockerfile"
    "docker-compose.yml"
    "APIFlask.py"
    "nginx-ssl.conf"
    "prometheus.yml"
    "prometheus-alerts.yml"
)

MISSING_FILES=()
for file in "${REQUIRED_FILES[@]}"; do
    if [ ! -f "$file" ]; then
        MISSING_FILES+=("$file")
    fi
done

if [ ${#MISSING_FILES[@]} -gt 0 ]; then
    echo -e "${RED}✗ Fichiers manquants:${NC}"
    for file in "${MISSING_FILES[@]}"; do
        echo -e "${RED}  - $file${NC}"
    done
    exit 1
fi
echo -e "${GREEN}✓ Prérequis vérifiés${NC}"

# Sauvegarde avant déploiement
if [ "$SKIP_BACKUP" = false ]; then
    echo -e "${YELLOW}[2/7] Sauvegarde avant déploiement...${NC}"
    if [ -f "scripts/backup.sh" ]; then
        bash scripts/backup.sh
        echo -e "${GREEN}✓ Sauvegarde effectuée${NC}"
    else
        echo -e "${YELLOW}⚠ Script de backup introuvable${NC}"
    fi
else
    echo -e "${YELLOW}[2/7] Sauvegarde ignorée${NC}"
fi

# Configuration SSL
if [ "$SETUP_SSL" = true ]; then
    echo -e "${YELLOW}[3/7] Configuration SSL...${NC}"
    if [ "$DOMAIN" = "localhost" ]; then
        echo "Génération d'un certificat auto-signé..."
        mkdir -p ssl
        openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
            -keyout ssl/key.pem \
            -out ssl/cert.pem \
            -subj "/CN=localhost"
        echo -e "${GREEN}✓ Certificat auto-signé généré${NC}"
    else
        if [ -f "scripts/setup-ssl.sh" ]; then
            bash scripts/setup-ssl.sh "$DOMAIN" "admin@${DOMAIN}"
            echo -e "${GREEN}✓ Certificat Let's Encrypt configuré${NC}"
        else
            echo -e "${YELLOW}⚠ Script setup-ssl.sh introuvable${NC}"
        fi
    fi
else
    echo -e "${YELLOW}[3/7] Configuration SSL ignorée${NC}"
fi

# Arrêter les services existants
echo -e "${YELLOW}[4/7] Arrêt des services existants...${NC}"
docker compose --profile prod down
echo -e "${GREEN}✓ Services arrêtés${NC}"

# Build des images
echo -e "${YELLOW}[5/7] Construction des images...${NC}"
docker compose --profile prod build --no-cache
if [ $? -ne 0 ]; then
    echo -e "${RED}✗ Erreur lors de la construction${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Images construites${NC}"

# Démarrage des services
echo -e "${YELLOW}[6/7] Démarrage des services...${NC}"
docker compose --profile prod up -d
echo -e "${GREEN}✓ Services démarrés${NC}"

# Attendre le démarrage
echo -e "${YELLOW}[7/7] Attente du démarrage complet...${NC}"
sleep 15

# Vérification de santé
echo ""
echo -e "${YELLOW}Vérification de santé...${NC}"
MAX_RETRIES=30
RETRY_COUNT=0
ALL_HEALTHY=false

while [ $RETRY_COUNT -lt $MAX_RETRIES ] && [ "$ALL_HEALTHY" = false ]; do
    sleep 2
    RETRY_COUNT=$((RETRY_COUNT + 1))
    
    if curl -f -s http://localhost/health > /dev/null 2>&1; then
        ALL_HEALTHY=true
        echo -e "${GREEN}✓ Services opérationnels${NC}"
    else
        echo -n "."
    fi
done

if [ "$ALL_HEALTHY" = false ]; then
    echo ""
    echo -e "${YELLOW}⚠ Vérifiez les logs: docker compose --profile prod logs${NC}"
fi

# Résumé
echo ""
echo "========================================"
echo -e "${GREEN}  Déploiement Production Avancé Terminé${NC}"
echo "========================================"
echo ""
echo -e "${YELLOW}Services disponibles:${NC}"
echo -e "${CYAN}  - API: http://localhost${NC}"
echo -e "${CYAN}  - Prometheus: http://localhost:9090${NC}"
echo -e "${CYAN}  - Grafana: http://localhost:3000 (admin/admin)${NC}"
echo ""
echo -e "${YELLOW}Commandes utiles:${NC}"
echo "  Logs: docker compose --profile prod logs -f"
echo "  Health: ./scripts/health-check.sh"
echo "  Backup: ./scripts/backup.sh"
echo ""

