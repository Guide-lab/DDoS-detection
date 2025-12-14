# Guide de Déploiement - Résumé Exécutif

## 🎯 Déploiement Rapide

### Windows (PowerShell)

```powershell
# Développement
.\scripts\deploy.ps1 -Environment dev

# Production (avec monitoring)
.\scripts\deploy.ps1 -Environment prod
```

### Linux (Bash)

```bash
# Rendre exécutable
chmod +x scripts/deploy.sh

# Développement
./scripts/deploy.sh dev

# Production
./scripts/deploy.sh prod
```

---

## 📋 Fichiers Créés pour le Déploiement

1. **`nginx.conf`** - Configuration Nginx (reverse proxy)
2. **`scripts/deploy.ps1`** - Script de déploiement Windows
3. **`scripts/deploy.sh`** - Script de déploiement Linux
4. **`GUIDE_DEPLOIEMENT_RAPIDE.md`** - Guide détaillé étape par étape
5. **`prometheus.yml`** - Configuration Prometheus mise à jour

---

## 🚀 Commandes de Déploiement

### Développement (Port 8088)

```bash
docker compose build
docker compose up -d
```

**Accès :**
- API : http://localhost:8088

### Production (Ports 80, 9090, 3000)

```bash
docker compose --profile prod build
docker compose --profile prod up -d
```

**Accès :**
- API : http://localhost (via Nginx)
- Prometheus : http://localhost:9090
- Grafana : http://localhost:3000 (admin/admin)

---

## ✅ Vérification Post-Déploiement

1. **Vérifier les conteneurs :**
   ```bash
   docker compose ps
   ```

2. **Tester l'API :**
   ```bash
   curl http://localhost:8088/  # Dev
   curl http://localhost/health  # Prod
   ```

3. **Vérifier les métriques :**
   - Prometheus : http://localhost:9090/targets
   - Grafana : http://localhost:3000

---

## 📚 Documentation

- **Guide rapide** : `GUIDE_DEPLOIEMENT_RAPIDE.md`
- **Guide production** : `DEPLOIEMENT_PRODUCTION.md`
- **Métriques** : `EXPLICATION_METRIQUES_DASHBOARD.md`

---

**Prêt pour le déploiement !** 🎉

