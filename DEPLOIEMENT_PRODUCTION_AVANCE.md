# Guide de Déploiement Production Avancé
## Système de Détection DDoS avec CNN

---

## 📋 Table des Matières

1. [Prérequis Avancés](#prérequis-avancés)
2. [Configuration SSL/TLS](#configuration-ssltls)
3. [Alertes Prometheus](#alertes-prometheus)
4. [Sauvegardes Automatiques](#sauvegardes-automatiques)
5. [Monitoring Avancé](#monitoring-avancé)
6. [Sécurité Renforcée](#sécurité-renforcée)
7. [Scaling Horizontal](#scaling-horizontal)
8. [Maintenance et Opérations](#maintenance-et-opérations)

---

## 1. Prérequis Avancés

### Infrastructure Recommandée

| Composant | Minimum | Recommandé | Production |
|-----------|---------|------------|------------|
| **CPU** | 2 cores | 4 cores | 8+ cores |
| **RAM** | 4 GB | 8 GB | 16+ GB |
| **Disque** | 50 GB SSD | 100 GB SSD | 500+ GB SSD |
| **Réseau** | 100 Mbps | 1 Gbps | 10 Gbps |

### Logiciels Requis

- **Docker** : 20.10+
- **Docker Compose** : 2.0+
- **OpenSSL** : Pour génération de certificats
- **Certbot** : Pour Let's Encrypt (production)
- **Cron** : Pour tâches planifiées

---

## 2. Configuration SSL/TLS

### Option A : Let's Encrypt (Production)

```bash
# 1. Configurer votre domaine pour pointer vers votre serveur
# DNS A record: votre-domaine.com -> IP_SERVEUR

# 2. Exécuter le script de configuration SSL
chmod +x scripts/setup-ssl.sh
./scripts/setup-ssl.sh votre-domaine.com votre-email@example.com

# 3. Modifier docker-compose.yml pour utiliser nginx-ssl.conf
# Remplacer:
#   - ./nginx.conf:/etc/nginx/nginx.conf:ro
# Par:
#   - ./nginx-ssl.conf:/etc/nginx/nginx.conf:ro

# 4. Redémarrer Nginx
docker compose restart reverse-proxy
```

### Option B : Certificat Auto-signé (Test)

```bash
# Générer un certificat auto-signé
mkdir -p ssl
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout ssl/key.pem \
  -out ssl/cert.pem \
  -subj "/CN=localhost"
```

### Vérification SSL

```bash
# Tester la configuration SSL
openssl s_client -connect localhost:443 -servername votre-domaine.com

# Vérifier la validité du certificat
openssl x509 -in ssl/cert.pem -text -noout
```

---

## 3. Alertes Prometheus

### Configuration des Alertes

Le fichier `prometheus-alerts.yml` contient les règles d'alertes suivantes :

1. **HighAttackRate** : Taux d'attaques > 10/sec pendant 2 minutes
2. **APIUnavailable** : API indisponible pendant 1 minute
3. **HighLatency** : Latence P95 > 2s pendant 5 minutes
4. **HighBlockedIPs** : Plus de 1000 IPs bloquées
5. **FrequentRateLimiting** : Rate limiting déclenché > 5/sec
6. **NoAttacksDetected** : Aucune attaque détectée malgré le trafic
7. **PrometheusScrapeFailure** : Échec de scraping Prometheus
8. **HighMemoryUsage** : Utilisation mémoire > 90%
9. **HighCPUUsage** : Utilisation CPU > 80%

### Intégration avec Alertmanager

**Créer `alertmanager.yml` :**

```yaml
global:
  resolve_timeout: 5m

route:
  group_by: ['alertname', 'cluster', 'service']
  group_wait: 10s
  group_interval: 10s
  repeat_interval: 12h
  receiver: 'web.hook'
  routes:
    - match:
        severity: critical
      receiver: 'critical-alerts'
    - match:
        severity: warning
      receiver: 'warning-alerts'

receivers:
  - name: 'web.hook'
    webhook_configs:
      - url: 'http://localhost:5001/webhook'
  
  - name: 'critical-alerts'
    email_configs:
      - to: 'admin@example.com'
        from: 'alerts@example.com'
        smarthost: 'smtp.example.com:587'
        auth_username: 'alerts@example.com'
        auth_password: 'password'
  
  - name: 'warning-alerts'
    slack_configs:
      - api_url: 'https://hooks.slack.com/services/YOUR/WEBHOOK/URL'
        channel: '#ddos-alerts'
```

**Ajouter Alertmanager à `docker-compose.yml` :**

```yaml
  alertmanager:
    image: prom/alertmanager:v0.27.0
    container_name: alertmanager
    profiles: ["prod"]
    ports:
      - "9093:9093"
    volumes:
      - ./alertmanager.yml:/etc/alertmanager/alertmanager.yml:ro
    command:
      - '--config.file=/etc/alertmanager/alertmanager.yml'
      - '--storage.path=/alertmanager'
    restart: unless-stopped
```

---

## 4. Sauvegardes Automatiques

### Configuration Cron (Linux)

```bash
# Ajouter une tâche cron pour sauvegarde quotidienne
crontab -e

# Sauvegarde quotidienne à 2h du matin
0 2 * * * /opt/ddos-detection/scripts/backup.sh >> /var/log/ddos-backup.log 2>&1
```

### Configuration Task Scheduler (Windows)

```powershell
# Créer une tâche planifiée PowerShell
$Action = New-ScheduledTaskAction -Execute "PowerShell.exe" `
    -Argument "-File C:\path\to\scripts\backup.ps1"
$Trigger = New-ScheduledTaskTrigger -Daily -At 2am
Register-ScheduledTask -TaskName "DDoS Backup" -Action $Action -Trigger $Trigger
```

### Vérification des Sauvegardes

```bash
# Lister les sauvegardes
ls -lh backups/

# Vérifier le contenu d'une sauvegarde
tar -tzf backups/ddos_backup_YYYYMMDD_HHMMSS.tar.gz

# Restaurer une sauvegarde
tar -xzf backups/ddos_backup_YYYYMMDD_HHMMSS.tar.gz -C /tmp/restore
```

---

## 5. Monitoring Avancé

### Métriques Système avec Node Exporter

**Ajouter à `docker-compose.yml` :**

```yaml
  node-exporter:
    image: prom/node-exporter:v1.7.0
    container_name: node-exporter
    profiles: ["prod"]
    ports:
      - "9100:9100"
    volumes:
      - /proc:/host/proc:ro
      - /sys:/host/sys:ro
      - /:/rootfs:ro
    command:
      - '--path.procfs=/host/proc'
      - '--path.sysfs=/host/sys'
      - '--collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc)($$|/)'
    restart: unless-stopped
```

**Ajouter à `prometheus.yml` :**

```yaml
  - job_name: 'node-exporter'
    static_configs:
      - targets: ['node-exporter:9100']
```

### Dashboard Grafana pour Métriques Système

Créer un dashboard supplémentaire pour surveiller :
- Utilisation CPU/RAM
- Espace disque
- Réseau (bande passante)
- Performance des conteneurs

---

## 6. Sécurité Renforcée

### Firewall (iptables)

```bash
# Règles de base
iptables -A INPUT -i lo -j ACCEPT
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
iptables -A INPUT -p tcp --dport 22 -j ACCEPT  # SSH
iptables -A INPUT -p tcp --dport 80 -j ACCEPT   # HTTP
iptables -A INPUT -p tcp --dport 443 -j ACCEPT  # HTTPS
iptables -A INPUT -j DROP

# Sauvegarder les règles
iptables-save > /etc/iptables/rules.v4
```

### Fail2Ban (Protection SSH)

```bash
# Installer Fail2Ban
apt-get install fail2ban

# Configuration pour SSH
cat > /etc/fail2ban/jail.local << EOF
[sshd]
enabled = true
port = 22
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 3600
EOF

systemctl restart fail2ban
```

### Rotation des Logs

**Configuration logrotate :**

```bash
cat > /etc/logrotate.d/ddos-detection << EOF
/var/log/ddos/*.log {
    daily
    rotate 30
    compress
    delaycompress
    missingok
    notifempty
    create 0640 root root
    sharedscripts
    postrotate
        docker compose restart api_cnn_ddos_prod
    endscript
}
EOF
```

---

## 7. Scaling Horizontal

### Load Balancer avec Plusieurs Instances

**Modifier `docker-compose.yml` :**

```yaml
  api_cnn_ddos_prod:
    # ... configuration existante ...
    deploy:
      replicas: 3
      update_config:
        parallelism: 1
        delay: 10s
      restart_policy:
        condition: on-failure
```

**Mettre à jour `nginx.conf` :**

```nginx
upstream app_backend {
    least_conn;
    server api_cnn_ddos_prod_1:8088 max_fails=3 fail_timeout=30s;
    server api_cnn_ddos_prod_2:8088 max_fails=3 fail_timeout=30s;
    server api_cnn_ddos_prod_3:8088 max_fails=3 fail_timeout=30s;
    keepalive 32;
}
```

### Redis pour Cache des IPs Bloquées

**Ajouter Redis :**

```yaml
  redis:
    image: redis:7-alpine
    container_name: redis
    profiles: ["prod"]
    volumes:
      - redis-data:/data
    command: redis-server --appendonly yes
    restart: unless-stopped

volumes:
  redis-data:
```

**Modifier `APIFlask.py` pour utiliser Redis :**

```python
import redis

redis_client = redis.Redis(
    host=os.environ.get('REDIS_HOST', 'redis'),
    port=int(os.environ.get('REDIS_PORT', 6379)),
    db=0
)

def est_ip_bloquee(ip: str) -> bool:
    if redis_client.exists(f"blocked:{ip}"):
        return True
    return ip in IP_BLOQUEES
```

---

## 8. Maintenance et Opérations

### Script de Health Check Automatique

```bash
# Créer un script de monitoring
cat > /usr/local/bin/ddos-health-check.sh << 'EOF'
#!/bin/bash
API_URL="http://localhost:8088"
if ! curl -f -s "${API_URL}/" > /dev/null; then
    echo "API unhealthy, restarting..."
    docker compose restart api_cnn_ddos_prod
    # Envoyer une alerte
fi
EOF

chmod +x /usr/local/bin/ddos-health-check.sh

# Ajouter au cron (toutes les 5 minutes)
*/5 * * * * /usr/local/bin/ddos-health-check.sh
```

### Mise à Jour des Modèles ML

```bash
# Script de déploiement de modèle
cat > scripts/deploy-model.sh << 'EOF'
#!/bin/bash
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
docker compose restart api_cnn_ddos_prod

echo "Modèle déployé avec succès"
EOF

chmod +x scripts/deploy-model.sh
```

### Nettoyage des Données Anciennes

```bash
# Script de nettoyage Prometheus
cat > scripts/cleanup-prometheus.sh << 'EOF'
#!/bin/bash
# Nettoyer les données Prometheus > 30 jours
docker exec prometheus promtool tsdb clean \
  --path /prometheus \
  --retention.time 30d
EOF

chmod +x scripts/cleanup-prometheus.sh
```

---

## 📊 Checklist de Déploiement Production

### Pré-Déploiement
- [ ] Infrastructure provisionnée (CPU, RAM, Disque)
- [ ] Certificats SSL générés (Let's Encrypt ou auto-signé)
- [ ] Variables d'environnement configurées (.env)
- [ ] Modèles ML transférés et testés
- [ ] Firewall configuré
- [ ] Monitoring configuré (Prometheus, Grafana)
- [ ] Alertes configurées (Alertmanager)

### Déploiement
- [ ] Images Docker buildées
- [ ] Conteneurs démarrés avec profil prod
- [ ] Health checks passés
- [ ] Tests fonctionnels réussis
- [ ] Monitoring opérationnel
- [ ] SSL/TLS fonctionnel

### Post-Déploiement
- [ ] Sauvegardes automatiques configurées
- [ ] Alertes testées
- [ ] Documentation mise à jour
- [ ] Équipe formée
- [ ] Plan de rollback testé
- [ ] Monitoring des performances

---

## 🔧 Commandes Utiles

### Surveillance en Temps Réel

```bash
# Logs de tous les services
docker compose --profile prod logs -f

# Logs d'un service spécifique
docker compose --profile prod logs -f api_cnn_ddos_prod

# Métriques Prometheus
curl http://localhost:9090/api/v1/query?query=ddos_attacks_total

# État des conteneurs
docker compose --profile prod ps
```

### Maintenance

```bash
# Redémarrer un service
docker compose --profile prod restart api_cnn_ddos_prod

# Mettre à jour et redémarrer
docker compose --profile prod pull
docker compose --profile prod up -d

# Nettoyer les ressources Docker
docker system prune -af --volumes
```

---

**Date de création :** 2025-01-24  
**Version :** 1.0  
**Système :** DDoS Detection API avec CNN

