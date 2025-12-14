
"""import requests
import joblib
import pandas as pd

# URL de base de l'API
url_base = 'http://127.0.0.1:8800'

# Test du endpoint d'accueil
response = requests.get(f"{url_base}/")
print("Réponse du endpoint d'accueil:", response.text)

# Charger le scaler pour la mise à l'échelle des données
#scaler = joblib.load('scalers.pkl')

# Données d'exemple pour la prédiction
donnees_predire = {

    "Source_IP":'192.168.137.250',
    "Protocol": 6.0,
    "Fwd_Packet_Length_Max": 200,
    "Fwd_Packet_Length_Min": 50,
    "Fwd_Packet_Length_Mean": 100.5,
    "Flow_Packets_s": 0.304,
    "Fwd_Packets_s": 0.304,
    "Min_Packet_Length": 40,
    "Packet_Length_Mean": 120,
    "Average_Packet_Size": 90,
    "Avg_Fwd_Segment_Size": 85

}

# Création d'un DataFrame à partir des données d'entrée
df_predire = pd.DataFrame([donnees_predire])

# Appliquer le même prétraitement que celui utilisé lors de l'entraînement
# Supposons que seules les colonnes numériques sont utilisées dans le modèle
colonnes_utilisees = ['Protocol', 'Fwd_Packet_Length_Max', 'Fwd_Packet_Length_Min', 
                      'Fwd_Packet_Length_Mean', 'Flow_Packets_s', 'Fwd_Packets_s', 
                      'Min_Packet_Length', 'Packet_Length_Mean', 'Average_Packet_Size', 
                      'Avg_Fwd_Segment_Size']

# Filtrer les données d'entrée en fonction des colonnes utilisées
df_predire = df_predire[colonnes_utilisees]

# Mise à l'échelle des données d'entrée
X_predire_scaled = scaler.transform(df_predire)

# Test du endpoint de prédiction
response = requests.post(f"{url_base}/analyze_traffic", json=donnees_predire)
print("Réponse du endpoint de prédiction:", response.text)"""

import requests

# URL de base de l'API
url_base = 'http://127.0.0.1:8800'

# Test du endpoint d'accueil
response = requests.get(f"{url_base}/")
print("Réponse du endpoint d'accueil:", response.text)

# Données d'exemple pour la prédiction
donnees_predire = {
    "Source_IP": "192.168.137.250",
    "Protocol": 17,
    "Fwd_Packet_Length_Max": 0.0,
    "Fwd_Packet_Length_Min": 0.0,
    "Fwd_Packet_Length_Mean": 0.0,
    "Flow_Packets_s": 2000000.0	,
    "Fwd_Packets_s": 2000000.0,
    "Min_Packet_Length": 0.0,
    "Packet_Length_Mean": 0.0,
    "Average_Packet_Size": 2208.0,
    "Avg_Fwd_Segment_Size": 0.0
}

# Envoi de la requête POST à l'API
response = requests.post(f"{url_base}/analyze_traffic", json=donnees_predire)
print("Réponse du endpoint de prédiction:", response.text)


