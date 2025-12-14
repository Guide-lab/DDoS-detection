# Guide de Déploiement en Production
## Système de Détection d'Intrusions DDoS avec CNN

---

## Table des Matières

1. [Architectures de Déploiement](#architectures-de-déploiement)
2. [Prérequis et Préparation](#prérequis-et-préparation)
3. [Étapes de Déploiement](#étapes-de-déploiement)
4. [Configuration Réseau](#configuration-réseau)
5. [Intégration avec l'Infrastructure Existante](#intégration-avec-linfrastructure-existante)
6. [Sécurité et Hardening](#sécurité-et-hardening)
7. [Monitoring et Maintenance](#monitoring-et-maintenance)
8. [Scaling et Performance](#scaling-et-performance)
9. [Tests de Validation](#tests-de-validation)
10. [Plan de Rollback](#plan-de-rollback)

---

## 1. Architectures de Déploiement

### 1.1 Architecture On-Premise (Sur Site)

**Avantages :**
- Contrôle total sur les données et l'infrastructure
- Conformité réglementaire (données sensibles)
- Pas de dépendance à un fournisseur cloud
- Latence minimale pour le réseau interne

**Cas d'usage :**
- Entreprises avec données critiques
- Environnements réglementés (banque, santé, défense)
- Réseaux isolés (air-gapped)

**Schéma :**
```
Internet → Firewall → Load Balancer → Nginx → API CNN (Docker) → Backend Services
                                    ↓
                            Prometheus + Grafana
```

**Composants nécessaires :**
- Serveurs physiques ou VM (min. 4 CPU, 8 GB RAM)
- Docker Engine + Docker Compose
- Nginx (reverse proxy)
- Base de données pour logs (optionnel: PostgreSQL, InfluxDB)

---

### 1.2 Architecture Cloud (AWS/Azure/GCP)

**Avantages :**
- Scalabilité automatique
- Haute disponibilité intégrée
- Gestion simplifiée de l'infrastructure
- Coûts variables selon utilisation

**Cas d'usage :**
- Applications SaaS
- Startups et PME
- Déploiements multi-régions

#### Option A : AWS ECS/Fargate

**Schéma :**
```
Internet → CloudFront → ALB → ECS Task (API CNN) → RDS/ElastiCache
                                    ↓
                            CloudWatch Metrics → Grafana Cloud
```

**Services AWS requis :**
- **ECS/Fargate** : Orchestration des conteneurs
- **Application Load Balancer (ALB)** : Répartition de charge
- **CloudWatch** : Monitoring et logs
- **S3** : Stockage des modèles ML
- **Secrets Manager** : Gestion des tokens API
- **VPC** : Isolation réseau

**Configuration minimale ECS :**
```yaml
# task-definition.json
{
  "family": "ddos-detection-api",
  "cpu": "2048",
  "memory": "4096",
  "containerDefinitions": [{
    "name": "api-cnn",
    "image": "your-ecr-repo/api-cnn:latest",
    "portMappings": [{"containerPort": 8088}],
    "environment": [
      {"name": "API_TOKEN", "valueFrom": "arn:aws:secretsmanager:..."},
      {"name": "PRED_THRESHOLD", "value": "0.05"}
    ],
    "logConfiguration": {
      "logDriver": "awslogs",
      "options": {
        "awslogs-group": "/ecs/ddos-detection",
        "awslogs-region": "us-east-1"
      }
    }
  }]
}
```

#### Option B : Azure Container Instances / AKS

**Services Azure requis :**
- **Azure Container Instances (ACI)** ou **AKS** : Orchestration
- **Azure Application Gateway** : Reverse proxy avec WAF
- **Azure Monitor** : Métriques et logs
- **Azure Key Vault** : Secrets
- **Azure Blob Storage** : Modèles ML

#### Option C : Google Cloud Run / GKE

**Services GCP requis :**
- **Cloud Run** : Serverless containers
- **Cloud Load Balancing** : Répartition de charge
- **Cloud Monitoring** : Métriques
- **Secret Manager** : Secrets
- **Cloud Storage** : Modèles ML

---

### 1.3 Architecture Hybride

**Avantages :**
- Flexibilité entre cloud et on-premise
- Migration progressive possible
- Optimisation des coûts

**Cas d'usage :**
- Migration cloud en cours
- Données critiques on-premise, API cloud
- Multi-cloud (rédundance)

**Schéma :**
```
On-Premise (Modèles ML) → VPN → Cloud (API) → Internet
```

---

### 1.4 Architecture Edge (CDN + Edge Computing)

**Avantages :**
- Détection au plus près de la source
- Réduction de la latence
- Protection distribuée

**Cas d'usage :**
- Applications globales (multi-régions)
- Trafic géographiquement dispersé
- Protection contre attaques volumétriques

**Schéma :**
```
Edge Locations (Cloudflare Workers / AWS Lambda@Edge)
    ↓
Central API (pour agrégation et ML avancé)
```

---

## 2. Prérequis et Préparation

### 2.1 Infrastructure

#### Serveurs Minimum (On-Premise)

| Composant | Spécifications Minimales | Recommandées |
|-----------|-------------------------|--------------|
| **API CNN** | 2 CPU, 4 GB RAM, 20 GB SSD | 4 CPU, 8 GB RAM, 50 GB SSD |
| **Nginx** | 1 CPU, 1 GB RAM | 2 CPU, 2 GB RAM |
| **Prometheus** | 1 CPU, 2 GB RAM, 50 GB SSD | 2 CPU, 4 GB RAM, 100 GB SSD |
| **Grafana** | 1 CPU, 1 GB RAM | 1 CPU, 2 GB RAM |

#### Système d'Exploitation

- **Linux** : Ubuntu 22.04 LTS, CentOS 8+, Debian 11+
- **Docker** : Version 20.10+
- **Docker Compose** : Version 2.0+

#### Réseau

- **Ports requis** :
  - `80/443` : Nginx (HTTP/HTTPS)
  - `8088` : API Flask (interne)
  - `9090` : Prometheus (monitoring)
  - `3000` : Grafana (dashboard)
- **Bande passante** : Minimum 100 Mbps, recommandé 1 Gbps

---

### 2.2 Fichiers et Ressources

#### Fichiers à préparer

```bash
# Structure de déploiement
production/
├── docker-compose.prod.yml
├── .env.production
├── nginx.conf
├── prometheus.yml
├── grafana-provisioning/
│   ├── datasources/
│   └── dashboards/
├── ssl/
│   ├── cert.pem
│   └── key.pem
├── models/
│   ├── mon_modele_cnn_leaky_relu_corrige111.h5
│   └── Scalers1.pkl
└── scripts/
    ├── deploy.sh
    ├── backup.sh
    └── health-check.sh
```

#### Variables d'Environnement (.env.production)

```bash
# Sécurité
API_TOKEN=<GENERATE_SECURE_TOKEN_64_CHARS>
PRED_THRESHOLD=0.05
PROBA_IS_BENIGN=true

# Modèles
CNN_MODEL_PATH=mon_modele_cnn_leaky_relu_corrige111.h5
SCALER_PATH=Scalers1.pkl

# Monitoring
PROMETHEUS_RETENTION=30d
GRAFANA_ADMIN_PASSWORD=<SECURE_PASSWORD>

# Réseau
API_HOST=0.0.0.0
API_PORT=8088
NGINX_PORT=80
NGINX_SSL_PORT=443

# Scaling
GUNICORN_WORKERS=2
GUNICORN_THREADS=4
GUNICORN_TIMEOUT=120
```

---

### 2.3 Génération de Tokens Sécurisés

```bash
# Générer un token API sécurisé (64 caractères)
python3 -c "import secrets; print(secrets.token_urlsafe(48))"

# Ou avec OpenSSL
openssl rand -hex 32
```

---

## 3. Étapes de Déploiement

### 3.1 Phase 1 : Préparation de l'Environnement

#### Étape 1.1 : Installation de Docker

```bash
# Ubuntu/Debian
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER

# Installer Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose
```

#### Étape 1.2 : Configuration du Firewall

```bash
# UFW (Ubuntu)
sudo ufw allow 22/tcp    # SSH
sudo ufw allow 80/tcp    # HTTP
sudo ufw allow 443/tcp   # HTTPS
sudo ufw enable

# Firewalld (CentOS/RHEL)
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --permanent --add-service=https
sudo firewall-cmd --reload
```

#### Étape 1.3 : Création des Répertoires

```bash
mkdir -p /opt/ddos-detection/{models,logs,ssl,backups}
chmod 755 /opt/ddos-detection
```

---

### 3.2 Phase 2 : Déploiement des Composants

#### Étape 2.1 : Cloner/Transférer le Code

```bash
cd /opt/ddos-detection
git clone <your-repo> . || scp -r <source>/* .
```

#### Étape 2.2 : Configuration des Fichiers

**docker-compose.prod.yml** (exemple minimaliste) :

```yaml
version: '3.8'

services:
  api_cnn_ddos_prod:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: api_cnn_ddos_prod
    restart: unless-stopped
    expose:
      - "8088"
    env_file:
      - .env.production
    volumes:
      - ./models:/app/models:ro
      - ./logs:/app/logs
      - ./ips_bloquees.json:/app/ips_bloquees.json
    healthcheck:
      test: ["CMD", "python", "-c", "import urllib.request,sys; urllib.request.urlopen('http://localhost:8088/',timeout=5); sys.exit(0)"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 60s
    deploy:
      resources:
        limits:
          cpus: '4'
          memory: 8G
        reservations:
          cpus: '2'
          memory: 4G

  reverse-proxy:
    image: nginx:1.25-alpine
    container_name: nginx_front
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf:ro
      - ./ssl:/etc/nginx/ssl:ro
    depends_on:
      - api_cnn_ddos_prod
    healthcheck:
      test: ["CMD", "wget", "--quiet", "--tries=1", "--spider", "http://localhost/health"]
      interval: 30s
      timeout: 5s
      retries: 3

  prometheus:
    image: prom/prometheus:v2.54.1
    container_name: prometheus
    restart: unless-stopped
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - prometheus-data:/prometheus
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
      - '--storage.tsdb.retention.time=30d'
    depends_on:
      - api_cnn_ddos_prod

  grafana:
    image: grafana/grafana:11.2.0
    container_name: grafana
    restart: unless-stopped
    ports:
      - "3000:3000"
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=${GRAFANA_ADMIN_PASSWORD}
      - GF_PATHS_PROVISIONING=/etc/grafana/provisioning
    volumes:
      - grafana-data:/var/lib/grafana
      - ./grafana-provisioning:/etc/grafana/provisioning:ro
      - ./grafana-dashboards:/var/lib/grafana/dashboards:ro
    depends_on:
      - prometheus

volumes:
  prometheus-data:
  grafana-data:
```

#### Étape 2.3 : Configuration Nginx avec TLS

**nginx.conf** (production avec HTTPS) :

```nginx
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log warn;
pid /var/run/nginx.pid;

events {
    worker_connections 2048;
    use epoll;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;
    
    log_format main '$remote_addr - $remote_user [$time_local] "$request" '
                    '$status $body_bytes_sent "$http_referer" '
                    '"$http_user_agent" "$http_x_forwarded_for"';
    
    access_log /var/log/nginx/access.log main;
    
    sendfile on;
    tcp_nopush on;
    tcp_nodelay on;
    keepalive_timeout 65;
    types_hash_max_size 2048;
    client_max_body_size 2m;
    
    # Rate limiting
    limit_req_zone $binary_remote_addr zone=perip:10m rate=10r/s;
    limit_req_zone $binary_remote_addr zone=api:10m rate=5r/s;
    
    # Upstream
    upstream app_backend {
        least_conn;
        server api_cnn_ddos_prod:8088 max_fails=3 fail_timeout=30s;
        keepalive 32;
    }
    
    # HTTP → HTTPS redirect
    server {
        listen 80;
        server_name _;
        return 301 https://$host$request_uri;
    }
    
    # HTTPS
    server {
        listen 443 ssl http2;
        server_name _;
        
        ssl_certificate /etc/nginx/ssl/cert.pem;
        ssl_certificate_key /etc/nginx/ssl/key.pem;
        ssl_protocols TLSv1.2 TLSv1.3;
        ssl_ciphers HIGH:!aNULL:!MD5;
        ssl_prefer_server_ciphers on;
        
        # Security headers
        add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
        add_header X-Frame-Options "DENY" always;
        add_header X-Content-Type-Options "nosniff" always;
        add_header X-XSS-Protection "1; mode=block" always;
        
        # Health check endpoint (sans rate limit)
        location /health {
            access_log off;
            proxy_pass http://app_backend/;
            proxy_set_header Host $host;
        }
        
        # API endpoints avec rate limiting
        location / {
            limit_req zone=perip burst=20 nodelay;
            limit_req zone=api burst=10 nodelay;
            
            proxy_pass http://app_backend;
            proxy_http_version 1.1;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_set_header Connection "";
            proxy_read_timeout 75s;
            proxy_connect_timeout 5s;
            proxy_send_timeout 10s;
        }
    }
}
```

#### Étape 2.4 : Génération de Certificats SSL

**Option A : Let's Encrypt (gratuit, automatique)**

```bash
# Installer Certbot
sudo apt-get install certbot python3-certbot-nginx

# Générer certificat
sudo certbot --nginx -d votre-domaine.com

# Renouvellement automatique
sudo certbot renew --dry-run
```

**Option B : Certificat Auto-signé (test uniquement)**

```bash
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout ssl/key.pem -out ssl/cert.pem \
  -subj "/CN=localhost"
```

---

### 3.3 Phase 3 : Démarrage et Vérification

#### Étape 3.1 : Build et Démarrage

```bash
cd /opt/ddos-detection

# Build des images
docker compose -f docker-compose.prod.yml build --no-cache

# Démarrage en arrière-plan
docker compose -f docker-compose.prod.yml up -d

# Vérification des logs
docker compose -f docker-compose.prod.yml logs -f api_cnn_ddos_prod
```

#### Étape 3.2 : Vérification de Santé

```bash
# Vérifier les conteneurs
docker compose -f docker-compose.prod.yml ps

# Test de l'API
curl -k https://localhost/health
curl -k -H "Authorization: Bearer $API_TOKEN" \
  -X POST https://localhost/analyze_traffic \
  -H "Content-Type: application/json" \
  -d @test_payload.json

# Vérifier Prometheus
curl http://localhost:9090/-/healthy

# Vérifier Grafana
curl http://localhost:3000/api/health
```

---

## 4. Configuration Réseau

### 4.1 Intégration avec un Load Balancer Externe

#### Configuration HAProxy

```haproxy
global
    log /dev/log local0
    maxconn 4096

defaults
    mode http
    timeout connect 5000ms
    timeout client 50000ms
    timeout server 50000ms

frontend http_front
    bind *:80
    redirect scheme https code 301 if !{ ssl_fc }

frontend https_front
    bind *:443 ssl crt /etc/ssl/certs/cert.pem
    option forwardfor
    http-request set-header X-Forwarded-Proto https
    
    # Health check
    acl is_health path /health
    use_backend health_backend if is_health
    
    # API
    default_backend api_backend

backend health_backend
    server api1 api_cnn_ddos_prod:8088 check

backend api_backend
    balance roundrobin
    option httpchk GET /health
    http-check expect status 200
    server api1 api_cnn_ddos_prod:8088 check
    server api2 api_cnn_ddos_prod:8088 check backup
```

---

### 4.2 Configuration IPTables pour Blocage Automatique

**Script de blocage IP (Linux)** :

```bash
#!/bin/bash
# /opt/ddos-detection/scripts/block_ip.sh

IP=$1
if [ -z "$IP" ]; then
    echo "Usage: $0 <IP_ADDRESS>"
    exit 1
fi

# Vérifier si l'IP est déjà bloquée
if iptables -C INPUT -s $IP -j DROP 2>/dev/null; then
    echo "IP $IP déjà bloquée"
    exit 0
fi

# Bloquer l'IP
iptables -I INPUT -s $IP -j DROP
iptables -I FORWARD -s $IP -j DROP

# Sauvegarder les règles
iptables-save > /etc/iptables/rules.v4

echo "IP $IP bloquée avec succès"
```

**Intégration dans APIFlask.py** :

```python
def bloquer_ip(ip: str):
    if platform.system() == "Linux":
        try:
            subprocess.run(
                ["/opt/ddos-detection/scripts/block_ip.sh", ip],
                check=True,
                timeout=5
            )
            logging.info(f"IP {ip} bloquée via iptables")
        except subprocess.CalledProcessError:
            logging.error(f"Échec du blocage IP {ip}")
```

---

### 4.3 Intégration avec un Firewall Cloud (AWS Security Groups, Azure NSG)

**AWS Security Groups** :

```python
import boto3

def bloquer_ip_aws(ip: str):
    ec2 = boto3.client('ec2')
    security_group_id = os.environ.get('AWS_SG_ID')
    
    try:
        ec2.authorize_security_group_egress(
            GroupId=security_group_id,
            IpPermissions=[{
                'IpProtocol': '-1',
                'IpRanges': [{
                    'CidrIp': f'{ip}/32',
                    'Description': f'Blocked by DDoS detection - {datetime.now()}'
                }]
            }]
        )
    except Exception as e:
        logging.error(f"Erreur blocage AWS: {e}")
```

---

## 5. Intégration avec l'Infrastructure Existante

### 5.1 Intégration avec un SIEM (Security Information and Event Management)

**Exemple : Intégration avec Splunk**

```python
import requests
import json

def envoyer_alerte_siem(ip: str, type_attaque: str, probabilite: float):
    splunk_url = os.environ.get('SPLUNK_HEC_URL')
    splunk_token = os.environ.get('SPLUNK_HEC_TOKEN')
    
    event = {
        "time": int(time.time()),
        "host": "ddos-detection-api",
        "source": "ddos_cnn",
        "sourcetype": "ddos_alert",
        "event": {
            "ip": ip,
            "type": type_attaque,
            "probability": probabilite,
            "severity": "high" if probabilite < 0.1 else "medium"
        }
    }
    
    headers = {
        "Authorization": f"Splunk {splunk_token}",
        "Content-Type": "application/json"
    }
    
    requests.post(
        f"{splunk_url}/services/collector/event",
        headers=headers,
        json=event,
        timeout=5
    )
```

---

### 5.2 Intégration avec un Système de Ticketing

**Exemple : Création automatique de ticket (Jira, ServiceNow)**

```python
from jira import JIRA

def creer_ticket_jira(ip: str, details: dict):
    jira = JIRA(
        server=os.environ.get('JIRA_URL'),
        basic_auth=(
            os.environ.get('JIRA_USER'),
            os.environ.get('JIRA_TOKEN')
        )
    )
    
    issue_dict = {
        'project': {'key': 'SEC'},
        'summary': f'DDoS Attack Detected from {ip}',
        'description': f"""
        IP Source: {ip}
        Probability: {details['probabilite']}
        Features: {json.dumps(details['resultats'], indent=2)}
        """,
        'issuetype': {'name': 'Incident'},
        'priority': {'name': 'High'}
    }
    
    jira.create_issue(fields=issue_dict)
```

---

### 5.3 Intégration avec un Webhook (Slack, Teams, Discord)

```python
def envoyer_webhook_slack(ip: str, details: dict):
    webhook_url = os.environ.get('SLACK_WEBHOOK_URL')
    
    payload = {
        "text": f"🚨 DDoS Attack Detected",
        "blocks": [
            {
                "type": "section",
                "text": {
                    "type": "mrkdwn",
                    "text": f"*IP Source:* {ip}\n*Probability:* {details['probabilite']:.4f}\n*Status:* Blocked"
                }
            }
        ]
    }
    
    requests.post(webhook_url, json=payload, timeout=5)
```

---

## 6. Sécurité et Hardening

### 6.1 Sécurisation de l'API

#### Authentification Renforcée

```python
# APIFlask.py - Ajout de rate limiting par token
from flask_limiter import Limiter
from flask_limiter.util import get_remote_address

limiter = Limiter(
    app=app,
    key_func=lambda: request.headers.get('Authorization', ''),
    default_limits=["100 per hour"]
)

@app.route('/analyze_traffic', methods=['POST'])
@require_token
@limiter.limit("10 per minute")
def analyze_traffic():
    # ...
```

#### Validation des Entrées

```python
from pydantic import BaseModel, validator, Field

class DonneesEntrer(BaseModel):
    Source_IP: str = Field(..., regex=r'^(\d{1,3}\.){3}\d{1,3}$')
    Fwd_Packet_Length_Max: float = Field(..., ge=0, le=65535)
    # ... autres champs avec validation
    
    @validator('Source_IP')
    def validate_ip(cls, v):
        parts = v.split('.')
        if not all(0 <= int(p) <= 255 for p in parts):
            raise ValueError('Invalid IP address')
        return v
```

---

### 6.2 Sécurisation des Conteneurs

**Dockerfile sécurisé** :

```dockerfile
FROM python:3.10-slim

# Créer un utilisateur non-root
RUN groupadd -r appuser && useradd -r -g appuser appuser

WORKDIR /app

# Copier uniquement les fichiers nécessaires
COPY requirements.txt .
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt

COPY --chown=appuser:appuser . .

# Passer à l'utilisateur non-root
USER appuser

EXPOSE 8088

CMD ["gunicorn", "--bind", "0.0.0.0:8088", "APIFlask:app", "--workers", "1", "--threads", "4"]
```

---

### 6.3 Chiffrement des Données Sensibles

**Utilisation de Vault (HashiCorp)** :

```python
import hvac

def get_secret(key: str):
    client = hvac.Client(url=os.environ.get('VAULT_ADDR'))
    client.token = os.environ.get('VAULT_TOKEN')
    
    secret = client.secrets.kv.v2.read_secret_version(path=f'secret/{key}')
    return secret['data']['data']['value']
```

---

### 6.4 Audit et Logging

**Configuration de logging structuré** :

```python
import logging
import json
from datetime import datetime

class JSONFormatter(logging.Formatter):
    def format(self, record):
        log_entry = {
            'timestamp': datetime.utcnow().isoformat(),
            'level': record.levelname,
            'message': record.getMessage(),
            'module': record.module,
            'ip': getattr(record, 'ip', None),
            'endpoint': getattr(record, 'endpoint', None)
        }
        return json.dumps(log_entry)

# Configuration
handler = logging.FileHandler('/app/logs/api.log')
handler.setFormatter(JSONFormatter())
app.logger.addHandler(handler)
app.logger.setLevel(logging.INFO)
```

---

## 7. Monitoring et Maintenance

### 7.1 Alertes Prometheus

**alerting.yml** :

```yaml
groups:
  - name: ddos_alerts
    interval: 30s
    rules:
      - alert: HighAttackRate
        expr: rate(ddos_attacks_total[5m]) > 10
        for: 2m
        labels:
          severity: critical
        annotations:
          summary: "High DDoS attack rate detected"
          description: "Attack rate is {{ $value }} attacks/sec"
      
      - alert: APIUnavailable
        expr: up{job="api_cnn_ddos"} == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "API is down"
      
      - alert: HighLatency
        expr: histogram_quantile(0.95, rate(ddos_request_duration_seconds_bucket[5m])) > 2
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High API latency detected"
```

---

### 7.2 Scripts de Maintenance

**backup.sh** :

```bash
#!/bin/bash
BACKUP_DIR="/opt/ddos-detection/backups"
DATE=$(date +%Y%m%d_%H%M%S)

# Backup des IPs bloquées
cp ips_bloquees.json "$BACKUP_DIR/ips_bloquees_$DATE.json"

# Backup de la base Prometheus
docker exec prometheus promtool tsdb create-blocks-from rules /prometheus/rules.yml /prometheus/backup_$DATE

# Nettoyage des anciens backups (> 30 jours)
find $BACKUP_DIR -type f -mtime +30 -delete
```

**health-check.sh** :

```bash
#!/bin/bash
API_URL="https://localhost/health"
MAX_RETRIES=3
RETRY_DELAY=5

for i in $(seq 1 $MAX_RETRIES); do
    if curl -f -s $API_URL > /dev/null; then
        echo "API is healthy"
        exit 0
    fi
    sleep $RETRY_DELAY
done

echo "API health check failed"
exit 1
```

---

### 7.3 Mise à Jour des Modèles ML

**Script de déploiement de modèle** :

```bash
#!/bin/bash
# deploy_model.sh

NEW_MODEL=$1
if [ -z "$NEW_MODEL" ]; then
    echo "Usage: $0 <model_file.h5>"
    exit 1
fi

# Backup de l'ancien modèle
cp models/mon_modele_cnn_leaky_relu_corrige111.h5 \
   models/backup_$(date +%Y%m%d).h5

# Copier le nouveau modèle
cp $NEW_MODEL models/mon_modele_cnn_leaky_relu_corrige111.h5

# Redémarrer l'API
docker compose -f docker-compose.prod.yml restart api_cnn_ddos_prod

echo "Modèle déployé avec succès"
```

---

## 8. Scaling et Performance

### 8.1 Scaling Horizontal (Multi-Instances)

**docker-compose.prod.yml avec scaling** :

```yaml
services:
  api_cnn_ddos_prod:
    # ... configuration existante
    deploy:
      replicas: 3
      update_config:
        parallelism: 1
        delay: 10s
      restart_policy:
        condition: on-failure
```

**Nginx avec plusieurs backends** :

```nginx
upstream app_backend {
    least_conn;
    server api_cnn_ddos_prod_1:8088 max_fails=3 fail_timeout=30s;
    server api_cnn_ddos_prod_2:8088 max_fails=3 fail_timeout=30s;
    server api_cnn_ddos_prod_3:8088 max_fails=3 fail_timeout=30s;
    keepalive 32;
}
```

---

### 8.2 Auto-Scaling (Cloud)

**AWS ECS Auto Scaling** :

```json
{
  "serviceName": "ddos-detection-api",
  "scalingPolicies": [{
    "policyName": "cpu-based-scaling",
    "policyType": "TargetTrackingScaling",
    "targetTrackingScalingPolicyConfiguration": {
      "targetValue": 70.0,
      "predefinedMetricSpecification": {
        "predefinedMetricType": "ECSServiceAverageCPUUtilization"
      },
      "scaleInCooldown": 300,
      "scaleOutCooldown": 60
    }
  }]
}
```

---

### 8.3 Optimisation des Performances

**Cache Redis pour les IPs bloquées** :

```python
import redis

redis_client = redis.Redis(
    host=os.environ.get('REDIS_HOST', 'localhost'),
    port=int(os.environ.get('REDIS_PORT', 6379)),
    db=0
)

def est_ip_bloquee(ip: str) -> bool:
    # Vérifier dans Redis d'abord (plus rapide)
    if redis_client.exists(f"blocked:{ip}"):
        return True
    
    # Fallback sur fichier JSON
    return ip in IP_BLOQUEES
```

**Optimisation Gunicorn** :

```bash
# Gunicorn avec plus de workers (si CPU disponible)
gunicorn --bind 0.0.0.0:8088 APIFlask:app \
  --workers 4 \
  --threads 2 \
  --worker-class sync \
  --timeout 120 \
  --max-requests 1000 \
  --max-requests-jitter 50
```

---

## 9. Tests de Validation

### 9.1 Tests de Charge

**Script de test avec Apache Bench** :

```bash
#!/bin/bash
# load_test.sh

API_URL="https://localhost/analyze_traffic"
TOKEN="your-api-token"
PAYLOAD='{"Source_IP":"192.168.1.100","Fwd_Packet_Length_Max":1200,...}'

# Test de charge : 1000 requêtes, 10 concurrentes
ab -n 1000 -c 10 \
   -H "Authorization: Bearer $TOKEN" \
   -H "Content-Type: application/json" \
   -p payload.json \
   $API_URL
```

**Test avec Locust** :

```python
# locustfile.py
from locust import HttpUser, task, between

class DDoSDetectionUser(HttpUser):
    wait_time = between(1, 3)
    
    def on_start(self):
        self.token = "your-api-token"
        self.headers = {
            "Authorization": f"Bearer {self.token}",
            "Content-Type": "application/json"
        }
    
    @task
    def analyze_traffic(self):
        payload = {
            "Source_IP": "192.168.1.100",
            "Fwd_Packet_Length_Max": 1200,
            # ... autres features
        }
        self.client.post("/analyze_traffic", json=payload, headers=self.headers)
```

---

### 9.2 Tests de Pénétration

**Scénarios de test** :

1. **Test de Rate Limiting** :
   ```bash
   for i in {1..100}; do
     curl -H "Authorization: Bearer $TOKEN" \
          https://localhost/analyze_traffic \
          -X POST -d @payload.json &
   done
   ```

2. **Test d'Injection SQL** :
   ```bash
   curl -H "Authorization: Bearer $TOKEN" \
        "https://localhost/ingress_check?q=' OR '1'='1" \
        -X GET
   ```

3. **Test de XSS** :
   ```bash
   curl -H "Authorization: Bearer $TOKEN" \
        "https://localhost/ingress_check?q=<script>alert('XSS')</script>" \
        -X GET
   ```

---

### 9.3 Tests de Récupération (Disaster Recovery)

**Scénario de test** :

```bash
# 1. Arrêter l'API
docker compose -f docker-compose.prod.yml stop api_cnn_ddos_prod

# 2. Vérifier que le load balancer détecte l'échec
curl https://localhost/health

# 3. Redémarrer l'API
docker compose -f docker-compose.prod.yml start api_cnn_ddos_prod

# 4. Vérifier la récupération
curl https://localhost/health
```

---

## 10. Plan de Rollback

### 10.1 Procédure de Rollback

**Script de rollback** :

```bash
#!/bin/bash
# rollback.sh

BACKUP_DATE=$1
if [ -z "$BACKUP_DATE" ]; then
    echo "Usage: $0 <YYYYMMDD>"
    exit 1
fi

# Restaurer le modèle
cp models/backup_${BACKUP_DATE}.h5 \
   models/mon_modele_cnn_leaky_relu_corrige111.h5

# Restaurer les IPs bloquées
cp backups/ips_bloquees_${BACKUP_DATE}.json \
   ips_bloquees.json

# Redémarrer les services
docker compose -f docker-compose.prod.yml restart api_cnn_ddos_prod

echo "Rollback effectué avec succès"
```

---

### 10.2 Points de Restauration

1. **Modèles ML** : Sauvegarder avant chaque déploiement
2. **Configuration** : Versionner dans Git
3. **Base de données** : Backup quotidien (si applicable)
4. **IPs bloquées** : Backup horaire

---

## Checklist de Déploiement

### Pré-Déploiement
- [ ] Infrastructure provisionnée
- [ ] Certificats SSL générés
- [ ] Variables d'environnement configurées
- [ ] Modèles ML transférés
- [ ] Firewall configuré
- [ ] Monitoring configuré

### Déploiement
- [ ] Images Docker buildées
- [ ] Conteneurs démarrés
- [ ] Health checks passés
- [ ] Tests fonctionnels réussis
- [ ] Monitoring opérationnel

### Post-Déploiement
- [ ] Documentation mise à jour
- [ ] Équipe formée
- [ ] Alertes configurées
- [ ] Backups planifiés
- [ ] Plan de rollback testé

---

## Ressources et Documentation

- **Docker** : https://docs.docker.com/
- **Nginx** : https://nginx.org/en/docs/
- **Prometheus** : https://prometheus.io/docs/
- **Grafana** : https://grafana.com/docs/
- **Gunicorn** : https://docs.gunicorn.org/

---

**Date de création** : 2025-01-24  
**Version** : 1.0  
**Auteur** : Système de Détection DDoS


