# Modèles Machine Learning

Ce répertoire contient les modèles de machine learning utilisés par le système de détection DDoS.

## Fichiers

- **`mon_modele_cnn_leaky_relu_corrige111.h5`** : Modèle CNN principal pour la détection d'attaques DDoS
- **`Scalers1.pkl`** : Scaler pour la normalisation des features (optionnel, désactivé actuellement)

## Utilisation

Les modèles sont automatiquement chargés par l'API Flask au démarrage. Le chemin par défaut est configuré via la variable d'environnement `CNN_MODEL_PATH`.

## Mise à Jour

Pour mettre à jour un modèle :

1. Sauvegarder l'ancien modèle :
   ```bash
   cp models/mon_modele_cnn_leaky_relu_corrige111.h5 models/backup_$(date +%Y%m%d).h5
   ```

2. Copier le nouveau modèle :
   ```bash
   cp nouveau_modele.h5 models/mon_modele_cnn_leaky_relu_corrige111.h5
   ```

3. Redémarrer l'API :
   ```bash
   docker compose restart api_cnn_ddos_prod
   ```

## Version

- **Modèle CNN** : Version corrigée avec LeakyReLU (corrige111)
- **Date de création** : 2025-01-24
- **Features** : 10 features sélectionnées

