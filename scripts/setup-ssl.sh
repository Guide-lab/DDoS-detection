#!/bin/bash
# Script de configuration SSL/TLS avec Let's Encrypt
# Nécessite un domaine configuré

set -e

DOMAIN="${1:-localhost}"
EMAIL="${2:-admin@example.com}"

echo "========================================"
echo "  Configuration SSL/TLS"
echo "========================================"
echo ""

# Créer le répertoire SSL
mkdir -p ssl

# Option 1 : Let's Encrypt (production)
if [ "$DOMAIN" != "localhost" ]; then
    echo "Configuration avec Let's Encrypt pour $DOMAIN..."
    
    # Installer certbot si nécessaire
    if ! command -v certbot &> /dev/null; then
        echo "Installation de certbot..."
        apt-get update
        apt-get install -y certbot python3-certbot-nginx
    fi
    
    # Générer le certificat
    certbot certonly --standalone -d $DOMAIN --email $EMAIL --agree-tos --non-interactive
    
    # Copier les certificats
    cp /etc/letsencrypt/live/$DOMAIN/fullchain.pem ssl/cert.pem
    cp /etc/letsencrypt/live/$DOMAIN/privkey.pem ssl/key.pem
    
    echo "✓ Certificats Let's Encrypt configurés"
    
    # Configurer le renouvellement automatique
    echo "0 0 * * * certbot renew --quiet --deploy-hook 'docker compose restart reverse-proxy'" | crontab -
    
else
    # Option 2 : Certificat auto-signé (développement/test)
    echo "Génération d'un certificat auto-signé pour localhost..."
    
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -keyout ssl/key.pem \
        -out ssl/cert.pem \
        -subj "/CN=localhost" \
        -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
    
    echo "✓ Certificat auto-signé généré"
    echo "⚠ Attention: Ce certificat n'est pas sécurisé pour la production!"
fi

echo ""
echo "========================================"
echo "  Configuration SSL terminée"
echo "========================================"
echo ""
echo "Pour utiliser HTTPS, modifiez nginx.conf pour utiliser nginx-ssl.conf"
echo "ou changez le volume dans docker-compose.yml:"
echo "  - ./nginx-ssl.conf:/etc/nginx/nginx.conf:ro"
echo ""

