#!/bin/bash
# Script de vérification de santé du système

set -e

API_URL="${API_URL:-http://localhost:8088}"
API_TOKEN="${API_TOKEN:-super-secret-token}"
MAX_RETRIES=3
RETRY_DELAY=5

# Couleurs
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo "========================================"
echo "  Vérification de santé du système"
echo "========================================"
echo ""

# 1. Vérifier Docker
echo -e "${YELLOW}[1/5] Vérification de Docker...${NC}"
if ! docker info &> /dev/null; then
    echo -e "${RED}✗ Docker n'est pas accessible${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Docker est accessible${NC}"

# 2. Vérifier les conteneurs
echo -e "${YELLOW}[2/5] Vérification des conteneurs...${NC}"
CONTAINERS=("api_cnn_ddos" "api_cnn_ddos_prod" "prometheus" "grafana" "nginx_front")
ALL_RUNNING=true

for container in "${CONTAINERS[@]}"; do
    if docker ps --format "{{.Names}}" | grep -q "^${container}$"; then
        STATUS=$(docker inspect --format='{{.State.Status}}' $container)
        if [ "$STATUS" = "running" ]; then
            echo -e "${GREEN}✓ $container est en cours d'exécution${NC}"
        else
            echo -e "${RED}✗ $container n'est pas en cours d'exécution (statut: $STATUS)${NC}"
            ALL_RUNNING=false
        fi
    else
        echo -e "${YELLOW}⚠ $container n'est pas démarré${NC}"
    fi
done

# 3. Vérifier l'API
echo -e "${YELLOW}[3/5] Vérification de l'API...${NC}"
RETRY_COUNT=0
API_HEALTHY=false

while [ $RETRY_COUNT -lt $MAX_RETRIES ] && [ "$API_HEALTHY" = false ]; do
    if curl -f -s "${API_URL}/" > /dev/null 2>&1; then
        API_HEALTHY=true
        echo -e "${GREEN}✓ API répond correctement${NC}"
    else
        RETRY_COUNT=$((RETRY_COUNT + 1))
        if [ $RETRY_COUNT -lt $MAX_RETRIES ]; then
            sleep $RETRY_DELAY
        fi
    fi
done

if [ "$API_HEALTHY" = false ]; then
    echo -e "${RED}✗ L'API ne répond pas${NC}"
    exit 1
fi

# 4. Vérifier Prometheus
echo -e "${YELLOW}[4/5] Vérification de Prometheus...${NC}"
if curl -f -s "http://localhost:9090/-/healthy" > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Prometheus est accessible${NC}"
else
    echo -e "${YELLOW}⚠ Prometheus n'est pas accessible${NC}"
fi

# 5. Vérifier Grafana
echo -e "${YELLOW}[5/5] Vérification de Grafana...${NC}"
if curl -f -s "http://localhost:3000/api/health" > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Grafana est accessible${NC}"
else
    echo -e "${YELLOW}⚠ Grafana n'est pas accessible${NC}"
fi

# Résumé
echo ""
echo "========================================"
if [ "$API_HEALTHY" = true ]; then
    echo -e "${GREEN}  Système opérationnel${NC}"
else
    echo -e "${RED}  Problèmes détectés${NC}"
fi
echo "========================================"
echo ""

