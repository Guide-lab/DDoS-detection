# Guide Explicatif des Métriques du Dashboard
## Système de Détection d'Intrusions DDoS - Interface Grafana

---

## Vue d'Ensemble

Le dashboard **"DDoS Detection - Network & Security"** fournit une vue en temps réel de l'activité du système de détection d'intrusions. Il affiche les métriques collectées par Prometheus depuis l'API Flask et permet de surveiller les attaques détectées, les blocages effectués, et la distribution des probabilités de prédiction du modèle CNN.

---

## 1. Panels de Statistiques Globales (Ligne Supérieure)

### 1.1 Total Requests (`ddos_requests_total`)

**Type de Panel :** Stat  
**Métrique Prometheus :** `sum(ddos_requests_total)`  
**Description :**

Affiche le nombre total cumulatif de toutes les requêtes reçues par l'API depuis le démarrage du système.

**Détails techniques :**
- **Type de métrique :** Counter (compteur monotone croissant)
- **Labels :** `endpoint` (chemin de l'endpoint) et `issue` (résultat : "ok", "blocked", "error", "rate_limited", "signature_block", "attaque_DDoS", "trafic_normal")
- **Incrémenté :** À chaque requête HTTP reçue sur n'importe quel endpoint (`/`, `/analyze_traffic`, `/ingress_check`, etc.)

**Interprétation :**
- **Valeur élevée :** Indique un trafic important vers l'API
- **Croissance rapide :** Peut indiquer une attaque volumétrique ou un pic de trafic légitime
- **Valeur stable :** Trafic normal et régulier

**Exemple d'utilisation :**
- Surveiller la charge globale du système
- Détecter des pics de trafic anormaux
- Évaluer l'efficacité du système de détection

---

### 1.2 Attacks Detected (`ddos_attacks_total`)

**Type de Panel :** Stat  
**Métrique Prometheus :** `sum(ddos_attacks_total)`  
**Description :**

Compte le nombre total d'attaques DDoS détectées par le modèle CNN depuis le démarrage du système.

**Détails techniques :**
- **Type de métrique :** Counter
- **Incrémenté :** Lorsque le modèle CNN prédit une attaque (probabilité ≤ `PRED_THRESHOLD`)
- **Condition de déclenchement :** `prediction_proba <= PRED_THRESHOLD` (par défaut 0.05)

**Interprétation :**
- **Valeur > 0 :** Des attaques ont été détectées
- **Croissance continue :** Attaque en cours ou multiples sources d'attaque
- **Valeur = 0 :** Aucune attaque détectée (trafic normal uniquement)

**Actions déclenchées lors d'une détection :**
1. L'IP source est ajoutée à la liste des IPs bloquées
2. Blocage réseau via iptables (si disponible)
3. Sauvegarde persistante dans `ips_bloquees.json`
4. Incrémentation des compteurs `ATTACKS_BY_IP` et `BLOCKS_BY_IP`

**Exemple d'utilisation :**
- Surveiller l'efficacité du modèle de détection
- Évaluer la fréquence des attaques
- Déclencher des alertes si le nombre dépasse un seuil

---

### 1.3 IP Bloquées (`ddos_blocks_by_ip_total`)

**Type de Panel :** Stat  
**Métrique Prometheus :** `sum(ddos_blocks_by_ip_total)`  
**Description :**

Affiche le nombre total d'IPs qui ont été bloquées (toutes raisons confondues).

**Détails techniques :**
- **Type de métrique :** Counter avec label `ip`
- **Incrémenté :** Chaque fois qu'une IP est bloquée pour une des raisons suivantes :
  - **Attaque détectée par le modèle** (`reason="model"`)
  - **Rate limiting dépassé** (`reason="rate_limit"`)
  - **Signature suspecte détectée** (`reason="signature"`)

**Interprétation :**
- **Valeur élevée :** Nombre important d'IPs malveillantes bloquées
- **Croissance rapide :** Attaque distribuée (DDoS) ou multiples sources
- **Valeur stable :** Blocages ponctuels, pas d'attaque massive

**Différence avec "Attacks Detected" :**
- "Attacks Detected" compte uniquement les détections par le modèle CNN
- "IP Bloquées" compte toutes les IPs bloquées, y compris celles bloquées par rate limiting ou signatures

**Exemple d'utilisation :**
- Évaluer l'efficacité globale du système de blocage
- Identifier les périodes d'activité malveillante
- Planifier la capacité de stockage pour la liste des IPs bloquées

---

## 2. Panel "Blocks by Reason" (`ddos_blocks_total`)

**Type de Panel :** Bar Gauge  
**Métrique Prometheus :** `sum by (reason) (ddos_blocks_total)`  
**Description :**

Affiche une répartition visuelle des blocages par raison (catégorie de blocage).

**Détails techniques :**
- **Type de métrique :** Counter avec label `reason`
- **Valeurs possibles du label `reason` :**
  - **`model`** : Blocage déclenché par une prédiction d'attaque du modèle CNN
  - **`rate_limit`** : Blocage déclenché par dépassement du seuil de rate limiting (120 requêtes/minute)
  - **`signature`** : Blocage déclenché par détection d'une signature d'attaque (SQLi, XSS, path traversal, etc.)

**Interprétation :**
- **Barres horizontales** : Chaque barre représente une catégorie de blocage
- **Longueur de la barre** : Proportion relative de chaque type de blocage
- **Couleurs** : Différenciation visuelle entre les catégories

**Analyse des patterns :**
- **`model` dominant :** Le modèle CNN détecte efficacement les attaques
- **`rate_limit` dominant :** Attaque volumétrique (DDoS) plutôt que sophistiquée
- **`signature` présent :** Tentatives d'injection ou d'exploitation de vulnérabilités

**Exemple d'utilisation :**
- Identifier le type d'attaques le plus fréquent
- Ajuster les seuils de détection selon les patterns observés
- Évaluer l'efficacité de chaque mécanisme de détection

---

## 3. Panel "Requests by Endpoint & Issue" (`ddos_requests_total`)

**Type de Panel :** Graph (Time Series)  
**Métrique Prometheus :** `sum by (endpoint,issue) (rate(ddos_requests_total[5m]))`  
**Description :**

Affiche l'évolution temporelle du taux de requêtes par endpoint et par résultat (issue).

**Détails techniques :**
- **Type de métrique :** Counter avec labels `endpoint` et `issue`
- **Fonction Prometheus :** `rate()` calcule le taux de variation par seconde sur une fenêtre de 5 minutes
- **Labels `endpoint` possibles :**
  - `/` : Endpoint d'accueil
  - `/analyze_traffic` : Endpoint d'analyse de trafic avec modèle CNN
  - `/ingress_check` : Endpoint de vérification d'entrée (rate limiting + signatures)
  - `model` : Requêtes traitées par le modèle (interne)
- **Labels `issue` possibles :**
  - `ok` : Requête traitée avec succès
  - `blocked` : IP déjà bloquée
  - `error` : Erreur lors du traitement
  - `rate_limited` : Rate limit dépassé
  - `signature_block` : Signature suspecte détectée
  - `attaque_DDoS` : Attaque détectée par le modèle
  - `trafic_normal` : Trafic normal détecté par le modèle

**Interprétation :**
- **Lignes multiples :** Chaque ligne représente une combinaison endpoint/issue
- **Pics soudains :** Indiquent des événements ponctuels (attaque, pic de trafic)
- **Tendances :** Montrent l'évolution du trafic dans le temps

**Analyse des patterns :**
- **`/ingress_check` avec `rate_limited` élevé :** Attaque volumétrique détectée tôt
- **`/analyze_traffic` avec `attaque_DDoS` :** Attaques sophistiquées nécessitant l'analyse du modèle
- **`error` fréquent :** Problème technique ou payloads malformés

**Exemple d'utilisation :**
- Surveiller la santé des endpoints
- Identifier les types d'erreurs les plus fréquents
- Détecter les pics de trafic anormaux

---

## 4. Panel "Prediction Probability Histogram" (`ddos_prediction_probability`)

**Type de Panel :** Bar Gauge  
**Métrique Prometheus :** `ddos_prediction_probability_bucket`  
**Description :**

Affiche la distribution des probabilités de prédiction du modèle CNN. Cette métrique montre comment le modèle classe le trafic entre "trafic normal" (probabilité élevée de BENIGN) et "attaque DDoS" (probabilité faible de BENIGN).

**Détails techniques :**
- **Type de métrique :** Histogram avec buckets prédéfinis
- **Buckets :** `[0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]`
- **Fonction Prometheus :** `rate()` calcule le taux d'observations par bucket sur 5 minutes
- **Calcul des barres :** Chaque barre représente le nombre d'observations dans un intervalle (différence entre buckets consécutifs)

**Interprétation des buckets :**
- **0.0-0.1 (rouge) :** Probabilité très faible de BENIGN → **Attaque DDoS très probable**
- **0.1-0.2 (orange) :** Probabilité faible → Attaque probable
- **0.2-0.5 (jaune) :** Zone de doute → Nécessite investigation
- **0.5-1.0 (vert) :** Probabilité élevée de BENIGN → **Trafic normal**

**Seuil de décision :**
- **`PRED_THRESHOLD`** (par défaut 0.05) : Si probabilité ≤ seuil → Attaque détectée
- Les valeurs en dessous du seuil déclenchent un blocage automatique

**Interprétation visuelle :**
- **Barres à gauche (0.0-0.3) :** Attaques détectées
- **Barres à droite (0.7-1.0) :** Trafic normal
- **Barres au centre (0.3-0.7) :** Zone d'incertitude (faux positifs/négatifs possibles)

**Analyse des patterns :**
- **Distribution bimodale :** Séparation claire entre trafic normal et attaques (bon modèle)
- **Distribution centrée :** Modèle incertain, nécessite réentraînement
- **Pic à gauche :** Nombreuses attaques détectées
- **Pic à droite :** Trafic principalement normal

**Exemple d'utilisation :**
- Évaluer la performance du modèle CNN
- Ajuster le seuil `PRED_THRESHOLD` selon la distribution observée
- Détecter les dérives du modèle (data drift)
- Identifier les faux positifs/négatifs potentiels

---

## 5. Panel "Top IPs - Attaques détectées" (`ddos_attacks_by_ip_total`)

**Type de Panel :** Table  
**Métrique Prometheus :** `topk(20, ddos_attacks_by_ip_total)`  
**Description :**

Affiche un tableau des 20 IPs ayant généré le plus d'attaques détectées par le modèle CNN.

**Détails techniques :**
- **Type de métrique :** Counter avec label `ip`
- **Fonction Prometheus :** `topk()` sélectionne les 20 valeurs les plus élevées
- **Tri :** Par ordre décroissant du nombre d'attaques

**Colonnes affichées :**
- **IP :** Adresse IP source
- **Valeur :** Nombre total d'attaques détectées depuis cette IP

**Interprétation :**
- **IPs en tête :** Sources les plus actives en termes d'attaques
- **Valeurs élevées :** IPs persistantes ou attaques répétées
- **Multiples IPs :** Attaque distribuée (DDoS)

**Analyse des patterns :**
- **Une seule IP dominante :** Attaque ciblée depuis une source unique
- **Multiples IPs avec valeurs similaires :** Attaque distribuée (botnet)
- **IPs géographiquement dispersées :** Attaque coordonnée internationale

**Exemple d'utilisation :**
- Identifier les sources d'attaques les plus actives
- Bloquer manuellement des IPs problématiques
- Analyser les patterns d'attaque pour améliorer la détection
- Générer des rapports de sécurité

---

## 6. Panel "Top IPs - Blocages" (`ddos_blocks_by_ip_total`)

**Type de Panel :** Table  
**Métrique Prometheus :** `topk(20, ddos_blocks_by_ip_total)`  
**Description :**

Affiche un tableau des 20 IPs ayant été bloquées le plus souvent (toutes raisons confondues).

**Détails techniques :**
- **Type de métrique :** Counter avec label `ip`
- **Fonction Prometheus :** `topk()` sélectionne les 20 valeurs les plus élevées
- **Incrémenté :** À chaque blocage d'une IP (modèle, rate limit, ou signature)

**Différence avec "Top IPs - Attaques détectées" :**
- **"Attaques détectées" :** Compte uniquement les détections par le modèle CNN
- **"Blocages" :** Compte tous les blocages, y compris rate limiting et signatures

**Interprétation :**
- **IPs en tête :** Sources les plus problématiques (bloquées plusieurs fois)
- **Valeurs élevées :** IPs persistantes malgré les blocages
- **Corrélation avec "Attaques détectées" :** Confirme les IPs malveillantes

**Analyse des patterns :**
- **IPs bloquées mais toujours actives :** Attaque persistante ou IPs multiples (botnet)
- **IPs avec un seul blocage :** Tentatives ponctuelles
- **IPs géographiquement similaires :** Attaque depuis une région spécifique

**Exemple d'utilisation :**
- Identifier les IPs les plus problématiques
- Analyser l'efficacité des blocages
- Détecter les tentatives de contournement (nouvelles IPs)
- Générer des listes de blocage pour d'autres systèmes

---

## 7. Panel "Flux de trafic par IP (animation)" (`ddos_requests_by_ip_total`)

**Type de Panel :** Time Series  
**Métrique Prometheus :** `topk(10, sum by (ip)(rate(ddos_requests_by_ip_total[1m])))`  
**Description :**

Affiche l'évolution temporelle du taux de requêtes par seconde pour les 10 IPs les plus actives.

**Détails techniques :**
- **Type de métrique :** Counter avec label `ip`
- **Fonction Prometheus :** `rate()` calcule le taux par seconde sur une fenêtre de 1 minute
- **Fonction Prometheus :** `topk()` sélectionne les 10 IPs avec le taux le plus élevé
- **Visualisation :** Lignes temporelles avec remplissage (fillOpacity: 80%)

**Interprétation :**
- **Lignes multiples :** Chaque ligne représente une IP différente
- **Hauteur des lignes :** Taux de requêtes par seconde
- **Évolution temporelle :** Montre les pics et les creux d'activité

**Analyse des patterns :**
- **Pics soudains :** Indiquent des attaques ou pics de trafic légitime
- **Lignes stables :** Trafic régulier et normal
- **Lignes qui montent rapidement :** Attaque volumétrique en cours
- **Multiples lignes simultanées :** Attaque distribuée (DDoS)

**Différence avec les autres panels :**
- **"Top IPs - Attaques détectées" :** Compte cumulatif depuis le démarrage
- **"Flux de trafic par IP" :** Taux instantané (requêtes/seconde) sur les dernières minutes

**Exemple d'utilisation :**
- Surveiller l'activité en temps réel
- Détecter les attaques volumétriques (DDoS)
- Identifier les IPs générant le plus de trafic
- Analyser les patterns temporels d'attaque

---

## Résumé des Métriques Prometheus

### Compteurs (Counters)

| Métrique | Labels | Description |
|----------|--------|-------------|
| `ddos_requests_total` | `endpoint`, `issue` | Total des requêtes par endpoint et résultat |
| `ddos_attacks_total` | - | Total des attaques détectées par le modèle |
| `ddos_blocks_total` | `reason` | Total des blocages par raison |
| `ddos_requests_by_ip_total` | `ip` | Total des requêtes par IP source |
| `ddos_attacks_by_ip_total` | `ip` | Total des attaques détectées par IP |
| `ddos_blocks_by_ip_total` | `ip` | Total des blocages par IP |

### Histogrammes (Histograms)

| Métrique | Buckets | Description |
|----------|---------|-------------|
| `ddos_prediction_probability` | `[0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]` | Distribution des probabilités de prédiction du modèle |

---

## Guide d'Interprétation Rapide

### Scénario 1 : Trafic Normal
- **Total Requests :** Croissance régulière et modérée
- **Attacks Detected :** 0 ou très faible
- **IP Bloquées :** 0 ou très faible
- **Blocks by Reason :** Vide ou très faible
- **Prediction Probability Histogram :** Pic à droite (0.7-1.0)
- **Top IPs - Attaques :** Vide ou valeurs très faibles
- **Flux de trafic :** Lignes stables et basses

### Scénario 2 : Attaque DDoS Volumétrique
- **Total Requests :** Croissance rapide et exponentielle
- **Attacks Detected :** Nombre élevé et croissant
- **IP Bloquées :** Nombre élevé
- **Blocks by Reason :** `rate_limit` dominant
- **Prediction Probability Histogram :** Pic à gauche (0.0-0.3)
- **Top IPs - Attaques :** Multiples IPs avec valeurs élevées
- **Flux de trafic :** Pics soudains sur multiples IPs

### Scénario 3 : Attaque Sophistiquée
- **Total Requests :** Croissance modérée
- **Attacks Detected :** Nombre modéré mais croissant
- **IP Bloquées :** Nombre modéré
- **Blocks by Reason :** `model` et `signature` présents
- **Prediction Probability Histogram :** Distribution mixte (gauche et droite)
- **Top IPs - Attaques :** Quelques IPs avec valeurs modérées
- **Flux de trafic :** Lignes modérées mais persistantes

### Scénario 4 : Faux Positifs (Modèle Trop Sensible)
- **Total Requests :** Croissance normale
- **Attacks Detected :** Nombre élevé mais suspect
- **IP Bloquées :** Nombre élevé
- **Blocks by Reason :** `model` dominant
- **Prediction Probability Histogram :** Pic au centre (0.3-0.7) ou distribution étalée
- **Top IPs - Attaques :** IPs légitimes bloquées
- **Action recommandée :** Ajuster `PRED_THRESHOLD` vers le haut

---

## Recommandations d'Utilisation

1. **Surveillance Continue :** Surveiller le dashboard en temps réel pendant les heures de pointe
2. **Alertes :** Configurer des alertes Prometheus pour :
   - `ddos_attacks_total` > seuil critique
   - `rate(ddos_requests_total[5m])` > seuil de trafic anormal
   - `ddos_blocks_total{reason="rate_limit"}` > seuil (attaque volumétrique)
3. **Analyse Rétrospective :** Utiliser les données historiques pour identifier les patterns d'attaque
4. **Optimisation :** Ajuster `PRED_THRESHOLD` selon la distribution observée dans l'histogramme
5. **Rapports :** Exporter les données des tables "Top IPs" pour générer des rapports de sécurité

---

**Date de création :** 2025-01-24  
**Version :** 1.0  
**Système :** DDoS Detection API avec CNN

