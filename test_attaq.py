import requests
import time

# URL de ton API
API_URL = "http://127.0.0.1:8800/analyze_traffic"

# Payload simulant une attaque DDoS (valeurs à adapter selon ton modèle)
attack_payload = {
    "Source_IP": "192.168.137.250",  # IP d'attaque (sera bloquée par ton API)
    "Protocol": 6.0,
    "Fwd_Packet_Length_Max": 200,
    "Fwd_Packet_Length_Min": 50,
    "Fwd_Packet_Length_Mean": 100.5,
    "Flow_Packets_s": 2000000.0,       # Débit anormalement élevé
    "Fwd_Packets_s": 2000000.0,
    "Min_Packet_Length": 40,
    "Packet_Length_Mean": 120,
    "Average_Packet_Size": 90,
    "Avg_Fwd_Segment_Size": 85
}

# Simulation d'une attaque DDoS : envoi de nombreuses requêtes rapidement
nombre_requetes = 1000

print("Début de la simulation d'une attaque DDoS...")

for i in range(nombre_requetes):
    try:
        response = requests.post(API_URL, json=attack_payload, timeout=5)
        print(f"Requête {i+1}: {response.json()}")
    except Exception as e:
        print(f"Erreur lors de la requête {i+1}: {e}")
    # Petite pause pour éviter de bloquer totalement la machine, ajustable selon tes besoins
    time.sleep(0.01)

print("Fin de la simulation d'attaque.")
