# Guide de Préparation de la Machine VM
## Système de Détection DDoS - Environnement Production

---

## 📋 Table des Matières

1. [Spécifications Recommandées](#spécifications-recommandées)
2. [Installation du Système d'Exploitation](#installation-du-système-dexploitation)
3. [Configuration Réseau](#configuration-réseau)
4. [Installation de Docker](#installation-de-docker)
5. [Configuration du Firewall](#configuration-du-firewall)
6. [Préparation des Répertoires](#préparation-des-répertoires)
7. [Configuration SSH](#configuration-ssh)
8. [Vérification et Tests](#vérification-et-tests)
9. [Checklist de Préparation](#checklist-de-préparation)

---

## 1. Spécifications Recommandées

### Configuration Minimale

| Composant | Minimum | Recommandé | Production |
|-----------|---------|------------|------------|
| **CPU** | 2 cores | 4 cores | 8+ cores |
| **RAM** | 4 GB | 8 GB | 16+ GB |
| **Disque** | 50 GB SSD | 100 GB SSD | 500+ GB SSD |
| **Réseau** | 100 Mbps | 1 Gbps | 10 Gbps |
| **OS** | Ubuntu 22.04 LTS | Ubuntu 22.04 LTS | Ubuntu 22.04 LTS |

### Recommandations

- **Type de stockage** : SSD pour de meilleures performances
- **Réseau** : IP publique statique recommandée
- **Virtualisation** : VMware, VirtualBox, KVM, ou cloud (AWS EC2, Azure VM, GCP Compute Engine)

---

## 2. Installation du Système d'Exploitation

### Option A : Ubuntu Server 22.04 LTS (Recommandé)

#### Téléchargement

```bash
# Télécharger depuis: https://ubuntu.com/download/server
# Version: Ubuntu Server 22.04.3 LTS (Jammy Jellyfish)
```

#### Installation

1. **Créer une clé USB bootable** avec Rufus (Windows) ou `dd` (Linux)
2. **Démarrer la VM** depuis la clé USB
3. **Options d'installation recommandées** :
   - **Hostname** : `ddos-detection-prod`
   - **User** : `ddos-admin` (ou votre choix)
   - **Partitionnement** : Automatique (ou manuel si nécessaire)
   - **Packages** : 
     - ✅ OpenSSH server
     - ✅ Docker (optionnel, on l'installera après)

#### Configuration Post-Installation

```bash
# Mettre à jour le système
sudo apt update && sudo apt upgrade -y

# Installer les outils de base
sudo apt install -y \
    curl \
    wget \
    git \
    vim \
    htop \
    net-tools \
    ufw \
    fail2ban \
    unattended-upgrades \
    apt-transport-https \
    ca-certificates \
    gnupg \
    lsb-release

# Configurer les mises à jour automatiques de sécurité
sudo dpkg-reconfigure -plow unattended-upgrades
```

---

## 3. Configuration Réseau

### Configuration IP Statique (Recommandé)

#### Ubuntu 22.04 (Netplan)

```bash
# Éditer la configuration réseau
sudo nano /etc/netplan/00-installer-config.yaml
```

**Configuration exemple :**

```yaml
network:
  version: 2
  renderer: networkd
  ethernets:
    eth0:  # Remplacer par votre interface réseau
      dhcp4: false
      addresses:
        - 192.168.1.100/24  # Votre IP statique
      routes:
        - to: default
          via: 192.168.1.1  # Votre passerelle
      nameservers:
        addresses:
          - 8.8.8.8
          - 8.8.4.4
```

**Appliquer la configuration :**

```bash
sudo netplan apply
sudo netplan --debug generate  # Vérifier la configuration
```

### Vérification Réseau

```bash
# Vérifier l'IP
ip addr show

# Vérifier la connectivité
ping -c 4 8.8.8.8

# Vérifier le DNS
nslookup google.com
```

### Configuration DNS

```bash
# Éditer /etc/resolv.conf (si nécessaire)
sudo nano /etc/resolv.conf

# Ajouter:
nameserver 8.8.8.8
nameserver 8.8.4.4
```

---

## 4. Installation de Docker

### Installation Docker Engine

```bash
# 1. Supprimer les anciennes versions
sudo apt-get remove docker docker-engine docker.io containerd runc

# 2. Ajouter la clé GPG officielle
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

# 3. Ajouter le dépôt Docker
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# 4. Installer Docker
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# 5. Vérifier l'installation
sudo docker --version
sudo docker compose version
```

### Configuration Docker

```bash
# Ajouter l'utilisateur au groupe docker (pour éviter sudo)
sudo usermod -aG docker $USER

# Redémarrer la session ou exécuter:
newgrp docker

# Vérifier que Docker fonctionne sans sudo
docker ps

# Configurer Docker pour démarrer au boot
sudo systemctl enable docker
sudo systemctl start docker

# Vérifier le statut
sudo systemctl status docker
```

### Configuration Docker Compose

Docker Compose est maintenant inclus dans Docker. Vérifier :

```bash
docker compose version
```

Si nécessaire, installer séparément :

```bash
# Télécharger la dernière version
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose

# Rendre exécutable
sudo chmod +x /usr/local/bin/docker-compose

# Vérifier
docker-compose --version
```

### Optimisation Docker

```bash
# Configurer le daemon Docker
sudo nano /etc/docker/daemon.json
```

**Configuration recommandée :**

```json
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  },
  "storage-driver": "overlay2",
  "default-address-pools": [
    {
      "base": "172.17.0.0/16",
      "size": 24
    }
  ]
}
```

**Appliquer :**

```bash
sudo systemctl restart docker
```

---

## 5. Configuration du Firewall

### UFW (Uncomplicated Firewall)

```bash
# Activer UFW
sudo ufw --force enable

# Autoriser SSH (IMPORTANT: avant de bloquer tout!)
sudo ufw allow 22/tcp comment 'SSH'

# Autoriser HTTP
sudo ufw allow 80/tcp comment 'HTTP'

# Autoriser HTTPS
sudo ufw allow 443/tcp comment 'HTTPS'

# Autoriser Prometheus (optionnel, pour accès externe)
sudo ufw allow 9090/tcp comment 'Prometheus'

# Autoriser Grafana (optionnel, pour accès externe)
sudo ufw allow 3000/tcp comment 'Grafana'

# Vérifier les règles
sudo ufw status verbose

# Activer le logging
sudo ufw logging on
```

### Firewalld (Alternative pour CentOS/RHEL)

```bash
# Installer firewalld
sudo yum install -y firewalld
sudo systemctl enable firewalld
sudo systemctl start firewalld

# Configurer les règles
sudo firewall-cmd --permanent --add-service=ssh
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --permanent --add-service=https
sudo firewall-cmd --permanent --add-port=9090/tcp
sudo firewall-cmd --permanent --add-port=3000/tcp

# Appliquer
sudo firewall-cmd --reload

# Vérifier
sudo firewall-cmd --list-all
```

### iptables (Configuration Avancée)

```bash
# Sauvegarder les règles actuelles
sudo iptables-save > /etc/iptables/rules.v4

# Règles de base
sudo iptables -A INPUT -i lo -j ACCEPT
sudo iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 22 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 80 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 443 -j ACCEPT
sudo iptables -A INPUT -j DROP

# Sauvegarder
sudo iptables-save > /etc/iptables/rules.v4

# Restaurer au boot (créer un service systemd)
sudo nano /etc/systemd/system/iptables-restore.service
```

**Contenu du service :**

```ini
[Unit]
Description=Restore iptables rules
Before=network-pre.target

[Service]
Type=oneshot
ExecStart=/sbin/iptables-restore /etc/iptables/rules.v4

[Install]
WantedBy=multi-user.target
```

**Activer :**

```bash
sudo systemctl enable iptables-restore
```

---

## 6. Préparation des Répertoires

### Créer la Structure de Répertoires

```bash
# Créer le répertoire principal
sudo mkdir -p /opt/ddos-detection
sudo chown $USER:$USER /opt/ddos-detection
cd /opt/ddos-detection

# Créer les sous-répertoires
mkdir -p {models,ssl,logs,backups,scripts}

# Créer les répertoires pour Grafana
mkdir -p grafana-provisioning/{datasources,dashboards}
mkdir -p grafana-dashboards

# Vérifier la structure
tree -L 2 /opt/ddos-detection
```

**Structure attendue :**

```
/opt/ddos-detection/
├── models/
├── ssl/
├── logs/
├── backups/
├── scripts/
├── grafana-provisioning/
│   ├── datasources/
│   └── dashboards/
└── grafana-dashboards/
```

### Permissions

```bash
# Permissions pour les répertoires
chmod 755 /opt/ddos-detection
chmod 700 /opt/ddos-detection/ssl  # Certificats sensibles
chmod 755 /opt/ddos-detection/{models,logs,backups,scripts}

# Créer un fichier .gitkeep dans ssl (pour Git)
touch /opt/ddos-detection/ssl/.gitkeep
```

---

## 7. Configuration SSH

### Sécurisation SSH

```bash
# Éditer la configuration SSH
sudo nano /etc/ssh/sshd_config
```

**Modifications recommandées :**

```bash
# Désactiver l'authentification root
PermitRootLogin no

# Changer le port SSH (optionnel, pour sécurité)
# Port 2222

# Désactiver l'authentification par mot de passe (utiliser les clés)
PasswordAuthentication no
PubkeyAuthentication yes

# Limiter les tentatives de connexion
MaxAuthTries 3
MaxSessions 2

# Timeout
ClientAliveInterval 300
ClientAliveCountMax 2
```

**Appliquer :**

```bash
# Tester la configuration
sudo sshd -t

# Redémarrer SSH
sudo systemctl restart sshd

# Vérifier le statut
sudo systemctl status sshd
```

### Configuration des Clés SSH

```bash
# Sur votre machine locale, générer une clé SSH
ssh-keygen -t ed25519 -C "votre-email@example.com"

# Copier la clé publique sur le serveur
ssh-copy-id -i ~/.ssh/id_ed25519.pub utilisateur@IP_SERVEUR

# Ou manuellement
cat ~/.ssh/id_ed25519.pub | ssh utilisateur@IP_SERVEUR "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys"
```

### Fail2Ban (Protection contre les attaques brute-force)

```bash
# Installer Fail2Ban
sudo apt install -y fail2ban

# Créer la configuration locale
sudo cp /etc/fail2ban/jail.conf /etc/fail2ban/jail.local

# Éditer la configuration
sudo nano /etc/fail2ban/jail.local
```

**Configuration recommandée :**

```ini
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 3

[sshd]
enabled = true
port = 22
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 3600
```

**Démarrer Fail2Ban :**

```bash
sudo systemctl enable fail2ban
sudo systemctl start fail2ban

# Vérifier le statut
sudo fail2ban-client status sshd
```

---

## 8. Vérification et Tests

### Script de Vérification

Créer un script de vérification :

```bash
cat > /opt/ddos-detection/scripts/verify-vm.sh << 'EOF'
#!/bin/bash
# Script de vérification de la VM

echo "========================================"
echo "  Vérification de la VM"
echo "========================================"
echo ""

# 1. Vérifier Docker
echo "[1/6] Vérification Docker..."
if command -v docker &> /dev/null; then
    docker --version
    docker ps
    echo "✓ Docker OK"
else
    echo "✗ Docker non installé"
fi

# 2. Vérifier Docker Compose
echo ""
echo "[2/6] Vérification Docker Compose..."
if command -v docker-compose &> /dev/null || docker compose version &> /dev/null; then
    docker compose version
    echo "✓ Docker Compose OK"
else
    echo "✗ Docker Compose non installé"
fi

# 3. Vérifier le réseau
echo ""
echo "[3/6] Vérification réseau..."
ip addr show | grep "inet "
ping -c 2 8.8.8.8 > /dev/null && echo "✓ Connectivité Internet OK" || echo "✗ Pas de connectivité Internet"

# 4. Vérifier le firewall
echo ""
echo "[4/6] Vérification firewall..."
if command -v ufw &> /dev/null; then
    sudo ufw status
elif command -v firewall-cmd &> /dev/null; then
    sudo firewall-cmd --list-all
else
    echo "⚠ Firewall non configuré"
fi

# 5. Vérifier l'espace disque
echo ""
echo "[5/6] Vérification espace disque..."
df -h / | tail -1
AVAILABLE=$(df / | tail -1 | awk '{print $4}')
if [ "$AVAILABLE" -gt 10485760 ]; then  # 10GB en KB
    echo "✓ Espace disque suffisant"
else
    echo "⚠ Espace disque faible"
fi

# 6. Vérifier les répertoires
echo ""
echo "[6/6] Vérification répertoires..."
REQUIRED_DIRS=("models" "ssl" "logs" "backups" "scripts")
for dir in "${REQUIRED_DIRS[@]}"; do
    if [ -d "/opt/ddos-detection/$dir" ]; then
        echo "✓ $dir existe"
    else
        echo "✗ $dir manquant"
    fi
done

echo ""
echo "========================================"
echo "  Vérification terminée"
echo "========================================"
EOF

chmod +x /opt/ddos-detection/scripts/verify-vm.sh
```

**Exécuter :**

```bash
/opt/ddos-detection/scripts/verify-vm.sh
```

---

## 9. Checklist de Préparation

### Pré-Installation

- [ ] VM créée avec les spécifications recommandées
- [ ] ISO Ubuntu Server 22.04 LTS téléchargé
- [ ] Clé USB bootable créée

### Installation Système

- [ ] Ubuntu Server installé
- [ ] Mises à jour système effectuées
- [ ] Outils de base installés
- [ ] Utilisateur non-root créé

### Configuration Réseau

- [ ] IP statique configurée (si nécessaire)
- [ ] DNS configuré
- [ ] Connectivité Internet vérifiée
- [ ] Ports ouverts dans le firewall de l'hôte (si VM)

### Docker

- [ ] Docker Engine installé
- [ ] Docker Compose installé
- [ ] Utilisateur ajouté au groupe docker
- [ ] Docker testé (docker ps fonctionne)

### Sécurité

- [ ] Firewall configuré (UFW ou firewalld)
- [ ] SSH sécurisé
- [ ] Clés SSH configurées
- [ ] Fail2Ban installé et configuré
- [ ] Authentification par mot de passe SSH désactivée

### Répertoires

- [ ] Structure de répertoires créée
- [ ] Permissions configurées
- [ ] Scripts de vérification créés

### Tests

- [ ] Script de vérification exécuté avec succès
- [ ] Tous les services démarrent correctement
- [ ] Accès SSH fonctionnel
- [ ] Docker fonctionne sans sudo

---

## 🚀 Prochaines Étapes

Une fois la VM préparée :

1. **Transférer le code** :
   ```bash
   # Depuis votre machine locale
   scp -r /chemin/vers/projet/* utilisateur@IP_SERVEUR:/opt/ddos-detection/
   ```

2. **Ou cloner depuis Git** :
   ```bash
   cd /opt/ddos-detection
   git clone https://github.com/votre-repo/ddos-detection.git .
   ```

3. **Configurer les variables d'environnement** :
   ```bash
   cp .env.production.example .env.production
   nano .env.production
   ```

4. **Déployer** :
   ```bash
   ./scripts/deploy-prod-avance.sh --setup-ssl
   ```

---

## 📚 Documentation Complémentaire

- **Guide de déploiement rapide** : `GUIDE_DEPLOIEMENT_RAPIDE.md`
- **Guide de déploiement production** : `DEPLOIEMENT_PRODUCTION.md`
- **Guide de déploiement avancé** : `DEPLOIEMENT_PRODUCTION_AVANCE.md`
- **Structure de production** : `STRUCTURE_PRODUCTION.md`

---

**Date de création :** 2025-01-24  
**Version :** 1.0

