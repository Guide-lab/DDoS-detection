#!/bin/bash
# Script de déploiement Bash pour Linux
# Système de Détection DDoS avec CNN

set -e  # Arrêter en cas d'erreur

ENVIRONMENT="${1:-dev}"
REBUILD="${2:-false}"
CLEAN="${3:-false}"

echo "========================================"
echo "  Déploiement DDoS Detection System"
echo "  Environnement: $ENVIRONMENT"
echo "========================================"
echo ""

# Couleurs
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Vérifier que Docker est installé et en cours d'exécution
echo -e "${YELLOW}[1/6] Vérification de Docker...${NC}"
if ! command -v docker &> /dev/null; then
    echo -e "${RED}✗ Docker n'est pas installé${NC}"
    exit 1
fi

if ! docker info &> /dev/null; then
    echo -e "${RED}✗ Docker n'est pas en cours d'exécution${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Docker est disponible${NC}"

# Nettoyage si demandé
if [ "$CLEAN" = "true" ]; then
    echo -e "${YELLOW}[2/6] Nettoyage des conteneurs et images...${NC}"
    docker compose down -v
    docker system prune -af --volumes
    echo -e "${GREEN}✓ Nettoyage terminé${NC}"
else
    echo -e "${YELLOW}[2/6] Arrêt des conteneurs existants...${NC}"
    docker compose down
    echo -e "${GREEN}✓ Conteneurs arrêtés${NC}"
fi

# Vérifier les fichiers nécessaires
echo -e "${YELLOW}[3/6] Vérification des fichiers nécessaires...${NC}"
REQUIRED_FILES=(
    "Dockerfile"
    "docker-compose.yml"
    "APIFlask.py"
    "requirements.txt"
    "mon_modele_cnn_leaky_relu_corrige111.h5"
    "nginx.conf"
    "prometheus.yml"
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
echo -e "${GREEN}✓ Tous les fichiers sont présents${NC}"

# Build des images
echo -e "${YELLOW}[4/6] Construction des images Docker...${NC}"
if [ "$REBUILD" = "true" ]; then
    docker compose build --no-cache
else
    docker compose build
fi

if [ $? -ne 0 ]; then
    echo -e "${RED}✗ Erreur lors de la construction${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Images construites avec succès${NC}"

# Démarrage des services
echo -e "${YELLOW}[5/6] Démarrage des services...${NC}"
if [ "$ENVIRONMENT" = "prod" ]; then
    docker compose --profile prod up -d
    echo -e "${GREEN}✓ Services de production démarrés:${NC}"
    echo -e "${CYAN}  - API: http://localhost${NC}"
    echo -e "${CYAN}  - Prometheus: http://localhost:9090${NC}"
    echo -e "${CYAN}  - Grafana: http://localhost:3000 (admin/admin)${NC}"
else
    docker compose up -d
    echo -e "${GREEN}✓ Services de développement démarrés:${NC}"
    echo -e "${CYAN}  - API: http://localhost:8088${NC}"
fi

# Attendre que les services soient prêts
echo -e "${YELLOW}[6/6] Attente du démarrage des services...${NC}"
sleep 10

# Vérification de santé
echo ""
echo -e "${YELLOW}Vérification de santé des services...${NC}"
MAX_RETRIES=30
RETRY_COUNT=0
ALL_HEALTHY=false

while [ $RETRY_COUNT -lt $MAX_RETRIES ] && [ "$ALL_HEALTHY" = false ]; do
    sleep 2
    RETRY_COUNT=$((RETRY_COUNT + 1))
    
    if [ "$ENVIRONMENT" = "prod" ]; then
        if curl -f -s http://localhost/health > /dev/null 2>&1; then
            ALL_HEALTHY=true
            echo -e "${GREEN}✓ Services opérationnels${NC}"
        else
            echo -n "."
        fi
    else
        if curl -f -s http://localhost:8088/ > /dev/null 2>&1; then
            ALL_HEALTHY=true
            echo -e "${GREEN}✓ Services opérationnels${NC}"
        else
            echo -n "."
        fi
    fi
done

if [ "$ALL_HEALTHY" = false ]; then
    echo ""
    echo -e "${YELLOW}⚠ Les services peuvent ne pas être complètement prêts${NC}"
    echo -e "${YELLOW}  Vérifiez les logs avec: docker compose logs${NC}"
fi

# Afficher les logs
echo ""
echo "========================================"
echo -e "${GREEN}  Déploiement terminé!${NC}"
echo "========================================"
echo ""
echo -e "${YELLOW}Commandes utiles:${NC}"
echo "  Voir les logs: docker compose logs -f"
echo "  Arrêter: docker compose down"
echo "  Redémarrer: docker compose restart"
echo ""

