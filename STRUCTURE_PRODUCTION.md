# Structure de Déploiement Production

Ce document décrit la structure recommandée pour le déploiement en production du système de détection DDoS.

## 📁 Structure Recommandée

```
production/
├── docker-compose.prod.yml      # Configuration Docker Compose pour production
├── .env.production              # Variables d'environnement (NE PAS COMMITER!)
├── nginx.conf                   # Configuration Nginx HTTP
├── nginx-ssl.conf               # Configuration Nginx HTTPS/TLS
├── prometheus.yml               # Configuration Prometheus
├── prometheus-alerts.yml        # Règles d'alertes Prometheus
├── Dockerfile                   # Image Docker de l'API
├── APIFlask.py                  # Code source de l'API
├── requirements.txt             # Dépendances Python
│
├── grafana-provisioning/        # Configuration Grafana
│   ├── datasources/
│   │   └── datasource.yml       # Source de données Prometheus
│   └── dashboards/
│       └── ddos_dashboard.yml   # Configuration du dashboard
│
├── grafana-dashboards/          # Dashboards Grafana
│   └── ddos.json                # Dashboard principal
│
├── ssl/                         # Certificats SSL/TLS
│   ├── cert.pem                 # Certificat (Let's Encrypt ou auto-signé)
│   └── key.pem                  # Clé privée
│
├── models/                      # Modèles Machine Learning
│   ├── mon_modele_cnn_leaky_relu_corrige111.h5  # Modèle CNN
│   └── Scalers1.pkl             # Scaler (optionnel)
│
├── logs/                        # Logs applicatifs
│   └── api.log                  # Logs de l'API
│
├── backups/                     # Sauvegardes
│   └── ddos_backup_YYYYMMDD_HHMMSS.tar.gz
│
└── scripts/                     # Scripts d'automatisation
    ├── deploy.sh                # Déploiement Linux
    ├── deploy.ps1               # Déploiement Windows
    ├── deploy-prod-avance.sh    # Déploiement production avancé Linux
    ├── deploy-prod-avance.ps1   # Déploiement production avancé Windows
    ├── backup.sh                # Sauvegarde Linux
    ├── backup.ps1               # Sauvegarde Windows
    ├── health-check.sh          # Vérification de santé
    ├── setup-ssl.sh             # Configuration SSL/TLS
    └── send_traffic_metrics.py # Génération de trafic de test
```

## 🔐 Fichiers Sensibles (NE PAS COMMITER)

Les fichiers suivants contiennent des informations sensibles et ne doivent **JAMAIS** être commités dans Git :

- `.env.production` - Tokens API, mots de passe
- `ssl/key.pem` - Clé privée SSL
- `ssl/cert.pem` - Certificat SSL (peut être commité si Let's Encrypt)
- `ips_bloquees.json` - Liste des IPs bloquées
- `logs/*.log` - Logs applicatifs

### Configuration .gitignore

Assurez-vous que votre `.gitignore` contient :

```gitignore
# Variables d'environnement
.env
.env.production
.env.local

# Certificats SSL
ssl/*.pem
ssl/*.key
ssl/*.crt
!ssl/.gitkeep

# Logs
logs/
*.log

# Sauvegardes
backups/
*.tar.gz
*.zip

# IPs bloquées
ips_bloquees.json

# Python
__pycache__/
*.pyc
*.pyo
*.pyd
.Python
env/
venv/
.venv

# Modèles ML (optionnel, selon votre politique)
# models/*.h5
# models/*.pkl
```

## 📦 Organisation des Modèles ML

Les modèles doivent être placés dans le répertoire `models/` :

```bash
models/
├── mon_modele_cnn_leaky_relu_corrige111.h5  # Modèle principal CNN
├── Scalers1.pkl                              # Scaler (optionnel)
└── README.md                                  # Documentation des modèles
```

**Note :** Le Dockerfile copie automatiquement le répertoire `models/` dans l'image Docker.

## 🔧 Configuration Docker Compose

### Fichier Principal : `docker-compose.prod.yml`

Ce fichier est spécifiquement conçu pour la production avec :
- Limites de ressources (CPU/RAM)
- Health checks avancés
- Volumes persistants
- Configuration SSL/TLS
- Monitoring (Prometheus + Grafana)

**Utilisation :**

```bash
# Déploiement
docker compose -f docker-compose.prod.yml --profile prod up -d

# Arrêt
docker compose -f docker-compose.prod.yml --profile prod down

# Logs
docker compose -f docker-compose.prod.yml --profile prod logs -f
```

## 🔐 Variables d'Environnement

### Fichier `.env.production`

Ce fichier contient toutes les variables d'environnement nécessaires. **Copiez `.env.production` et modifiez les valeurs selon votre environnement.**

**Génération de tokens sécurisés :**

```bash
# Linux/Mac
openssl rand -hex 32

# Windows PowerShell
[Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes([System.Guid]::NewGuid().ToString()))
```

## 📊 Monitoring

### Prometheus

- **Port :** 9090
- **Configuration :** `prometheus.yml`
- **Alertes :** `prometheus-alerts.yml`
- **Données :** Volume `prometheus-data` (rétention 30 jours)

### Grafana

- **Port :** 3000
- **Identifiants par défaut :** admin/admin (À CHANGER!)
- **Dashboards :** Provisionnés automatiquement depuis `grafana-dashboards/`
- **Données :** Volume `grafana-data`

## 🔒 Sécurité SSL/TLS

### Certificats

Les certificats doivent être placés dans `ssl/` :

```bash
ssl/
├── cert.pem    # Certificat public
└── key.pem     # Clé privée (NE JAMAIS COMMITER!)
```

### Génération

**Let's Encrypt (Production) :**
```bash
./scripts/setup-ssl.sh votre-domaine.com votre-email@example.com
```

**Auto-signé (Test/Développement) :**
```bash
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout ssl/key.pem \
  -out ssl/cert.pem \
  -subj "/CN=localhost"
```

## 💾 Sauvegardes

### Structure des Sauvegardes

Les sauvegardes sont stockées dans `backups/` avec le format :
```
ddos_backup_YYYYMMDD_HHMMSS.tar.gz
```

### Contenu d'une Sauvegarde

- IPs bloquées (`ips_bloquees.json`)
- Modèles ML (`models/`)
- Configurations (`docker-compose.yml`, `nginx.conf`, etc.)
- Données Prometheus (si disponible)
- Données Grafana (si disponible)

### Planification Automatique

**Linux (Cron) :**
```bash
# Sauvegarde quotidienne à 2h du matin
0 2 * * * /opt/ddos-detection/scripts/backup.sh
```

**Windows (Task Scheduler) :**
```powershell
$Action = New-ScheduledTaskAction -Execute "PowerShell.exe" `
    -Argument "-File C:\path\to\scripts\backup.ps1"
$Trigger = New-ScheduledTaskTrigger -Daily -At 2am
Register-ScheduledTask -TaskName "DDoS Backup" -Action $Action -Trigger $Trigger
```

## 🚀 Scripts de Déploiement

### Scripts Disponibles

| Script | Plateforme | Description |
|--------|------------|-------------|
| `deploy.sh` | Linux | Déploiement basique |
| `deploy.ps1` | Windows | Déploiement basique |
| `deploy-prod-avance.sh` | Linux | Déploiement production avancé |
| `deploy-prod-avance.ps1` | Windows | Déploiement production avancé |
| `backup.sh` | Linux | Sauvegarde |
| `backup.ps1` | Windows | Sauvegarde |
| `health-check.sh` | Linux | Vérification de santé |
| `setup-ssl.sh` | Linux | Configuration SSL/TLS |

## ✅ Checklist de Vérification

Avant le déploiement, vérifiez :

- [ ] Tous les fichiers de la structure sont présents
- [ ] `.env.production` est configuré avec des valeurs sécurisées
- [ ] Les certificats SSL sont générés (si HTTPS)
- [ ] Les modèles ML sont dans `models/`
- [ ] Les scripts sont exécutables (`chmod +x scripts/*.sh`)
- [ ] Les volumes Docker sont configurés
- [ ] Les ports ne sont pas déjà utilisés
- [ ] Le firewall est configuré
- [ ] Les sauvegardes sont planifiées

## 📚 Documentation Complémentaire

- **Guide de déploiement rapide** : `GUIDE_DEPLOIEMENT_RAPIDE.md`
- **Guide de déploiement production** : `DEPLOIEMENT_PRODUCTION.md`
- **Guide de déploiement avancé** : `DEPLOIEMENT_PRODUCTION_AVANCE.md`
- **Explication des métriques** : `EXPLICATION_METRIQUES_DASHBOARD.md`

---

**Date de création :** 2025-01-24  
**Version :** 1.0

