# Guide de Déploiement Rapide
## Système de Détection DDoS avec CNN

---

## 🚀 Déploiement en 5 Minutes

### Prérequis

- **Docker Desktop** installé et démarré
- **Windows 10/11** ou **Linux** (Ubuntu/Debian recommandé)
- **4 GB RAM minimum** (8 GB recommandé)
- **Ports disponibles** : 8088, 80, 9090, 3000

---

## Option 1 : Déploiement Windows (PowerShell)

### Étape 1 : Ouvrir PowerShell

Ouvrez PowerShell en tant qu'administrateur dans le dossier du projet.

### Étape 2 : Exécuter le script de déploiement

```powershell
# Déploiement en développement (port 8088)
.\scripts\deploy.ps1 -Environment dev

# Déploiement en production (avec Nginx, Prometheus, Grafana)
.\scripts\deploy.ps1 -Environment prod

# Rebuild complet (reconstruction des images)
.\scripts\deploy.ps1 -Environment prod -Rebuild

# Nettoyage complet avant déploiement
.\scripts\deploy.ps1 -Environment prod -Clean
```

### Étape 3 : Vérifier le déploiement

**Développement :**
- API : http://localhost:8088

**Production :**
- API : http://localhost (via Nginx)
- Prometheus : http://localhost:9090
- Grafana : http://localhost:3000 (admin/admin)

---

## Option 2 : Déploiement Linux (Bash)

### Étape 1 : Rendre le script exécutable

```bash
chmod +x scripts/deploy.sh
```

### Étape 2 : Exécuter le script de déploiement

```bash
# Déploiement en développement
./scripts/deploy.sh dev

# Déploiement en production
./scripts/deploy.sh prod

# Rebuild complet
./scripts/deploy.sh prod true

# Nettoyage complet
./scripts/deploy.sh prod true true
```

### Étape 3 : Vérifier le déploiement

Même que pour Windows.

---

## Option 3 : Déploiement Manuel avec Docker Compose

### Développement

```bash
# Build et démarrage
docker compose build
docker compose up -d

# Vérifier les logs
docker compose logs -f api_cnn_ddos

# Tester l'API
curl http://localhost:8088/
```

### Production

```bash
# Build et démarrage avec profil prod
docker compose --profile prod build
docker compose --profile prod up -d

# Vérifier les logs
docker compose --profile prod logs -f

# Tester l'API
curl http://localhost/health
```

---

## 🔧 Configuration

### Variables d'Environnement

1. **Copier le fichier d'exemple :**
   ```bash
   cp .env.example .env
   ```

2. **Modifier les valeurs dans `.env` :**
   - `API_TOKEN` : Générer un token sécurisé
   - `PRED_THRESHOLD` : Ajuster selon vos besoins (défaut: 0.05)
   - `GF_SECURITY_ADMIN_PASSWORD` : Changer le mot de passe Grafana

3. **Docker Compose chargera automatiquement `.env`**

### Générer un Token API Sécurisé

**PowerShell :**
```powershell
[Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes([System.Guid]::NewGuid().ToString()))
```

**Bash :**
```bash
openssl rand -hex 32
```

**Python :**
```python
import secrets
print(secrets.token_urlsafe(48))
```

---

## ✅ Vérification Post-Déploiement

### 1. Vérifier que les conteneurs sont en cours d'exécution

```bash
docker compose ps
```

Tous les conteneurs doivent être en état "Up" et "healthy".

### 2. Tester l'API

**Développement :**
```powershell
# PowerShell
Invoke-RestMethod -Uri "http://localhost:8088/" -Method GET

# Bash
curl http://localhost:8088/
```

**Production :**
```powershell
# PowerShell
Invoke-RestMethod -Uri "http://localhost/health" -Method GET

# Bash
curl http://localhost/health
```

### 3. Tester l'analyse de trafic

```powershell
# PowerShell
$token = "super-secret-token"
$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/json"
}
$body = @{
    Source_IP = "192.168.1.100"
    Protocol = 6
    Fwd_Packet_Length_Max = 1200
    Fwd_Packet_Length_Min = 40
    Fwd_Packet_Length_Mean = 300
    Flow_Packets_s = 120
    Fwd_Packets_s = 90
    Min_Packet_Length = 40
    Packet_Length_Mean = 280
    Average_Packet_Size = 300
    Avg_Fwd_Segment_Size = 150
    Down_Up_Ratio = 1.2
    SimillarHTTP = 0.05
} | ConvertTo-Json

Invoke-RestMethod -Uri "http://localhost:8088/analyze_traffic" -Method POST -Headers $headers -Body $body
```

### 4. Vérifier Prometheus

Ouvrir http://localhost:9090 et chercher les métriques :
- `ddos_requests_total`
- `ddos_attacks_total`
- `ddos_blocks_total`

### 5. Vérifier Grafana

1. Ouvrir http://localhost:3000
2. Se connecter avec `admin` / `admin`
3. Le dashboard "DDoS Detection - Network & Security" devrait être visible

---

## 🐛 Dépannage

### Les conteneurs ne démarrent pas

```bash
# Vérifier les logs
docker compose logs

# Vérifier les erreurs spécifiques
docker compose logs api_cnn_ddos
docker compose logs prometheus
docker compose logs grafana
```

### L'API ne répond pas

```bash
# Vérifier que le conteneur est en cours d'exécution
docker ps | grep api_cnn_ddos

# Vérifier les logs
docker compose logs -f api_cnn_ddos

# Vérifier le healthcheck
docker compose exec api_cnn_ddos python -c "import urllib.request; urllib.request.urlopen('http://localhost:8088/')"
```

### Prometheus ne scrape pas les métriques

1. Vérifier `prometheus.yml` :
   ```yaml
   - targets: ['api_cnn_ddos:8088']  # Pour dev
   # ou
   - targets: ['api_cnn_ddos_prod:8088']  # Pour prod
   ```

2. Vérifier dans Prometheus : http://localhost:9090/targets
   - Le target doit être "UP" et vert

### Grafana n'affiche pas de données

1. Vérifier la source de données Prometheus dans Grafana
2. Vérifier que Prometheus expose bien les métriques : http://localhost:8088/metrics
3. Générer du trafic pour peupler les métriques :
   ```bash
   python scripts/send_traffic_metrics.py --api-url http://localhost:8088 --token "super-secret-token"
   ```

### Erreur "iptables: command not found"

Le conteneur n'a pas les droits nécessaires. Vérifier dans `docker-compose.yml` :
```yaml
cap_add:
  - NET_ADMIN
```

### Port déjà utilisé

```bash
# Vérifier les ports utilisés
netstat -ano | findstr :8088  # Windows
lsof -i :8088  # Linux

# Modifier les ports dans docker-compose.yml si nécessaire
```

---

## 📊 Commandes Utiles

### Gestion des Conteneurs

```bash
# Voir les logs en temps réel
docker compose logs -f

# Voir les logs d'un service spécifique
docker compose logs -f api_cnn_ddos

# Redémarrer un service
docker compose restart api_cnn_ddos

# Arrêter tous les services
docker compose down

# Arrêter et supprimer les volumes
docker compose down -v

# Rebuild sans cache
docker compose build --no-cache
```

### Accès aux Conteneurs

```bash
# Accéder au shell du conteneur API
docker compose exec api_cnn_ddos bash

# Exécuter une commande dans le conteneur
docker compose exec api_cnn_ddos python -c "print('Hello')"

# Voir les variables d'environnement
docker compose exec api_cnn_ddos env
```

### Nettoyage

```bash
# Nettoyer les conteneurs arrêtés
docker compose down

# Nettoyer les images non utilisées
docker image prune -a

# Nettoyage complet (attention: supprime tout!)
docker system prune -af --volumes
```

---

## 🔄 Mise à Jour

### Mettre à jour le code

```bash
# 1. Arrêter les services
docker compose down

# 2. Mettre à jour le code (git pull, etc.)

# 3. Rebuild et redémarrer
docker compose build --no-cache
docker compose up -d
```

### Mettre à jour un modèle ML

```bash
# 1. Copier le nouveau modèle
cp nouveau_modele.h5 mon_modele_cnn_leaky_relu_corrige111.h5

# 2. Redémarrer le service API
docker compose restart api_cnn_ddos
```

---

## 📝 Prochaines Étapes

1. **Configurer les alertes Prometheus** (voir `DEPLOIEMENT_PRODUCTION.md`)
2. **Changer les mots de passe par défaut** (Grafana, API token)
3. **Configurer TLS/HTTPS** avec Let's Encrypt (production)
4. **Configurer les sauvegardes** des données Prometheus et Grafana
5. **Mettre en place la surveillance** avec des alertes email/Slack

---

## 📚 Documentation Complète

- **Guide de déploiement détaillé** : `DEPLOIEMENT_PRODUCTION.md`
- **Explication des métriques** : `EXPLICATION_METRIQUES_DASHBOARD.md`
- **Architecture système** : Voir la section architecture dans `DEPLOIEMENT_PRODUCTION.md`

---

**Date de création :** 2025-01-24  
**Version :** 1.0

