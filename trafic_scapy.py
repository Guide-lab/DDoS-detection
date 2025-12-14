
"""from scapy.all import sniff, IP
import requests
import time

# URL de ton API Flask
API_URL = "http://127.0.0.1:8800/analyze_traffic"

def process_packet(packet):
    if IP in packet:
        # Extraction des informations pour ce paquet
        source_ip = packet[IP].src
        protocol = packet[IP].proto
        pkt_length = len(packet)

        # Construction du dictionnaire de données pour ce paquet
        data = {
            "Source_IP": source_ip,
            "Protocol": float(protocol),
            "Fwd_Packet_Length_Max": float(pkt_length),
            "Fwd_Packet_Length_Min": float(pkt_length),
            "Fwd_Packet_Length_Mean": float(pkt_length),
            "Flow_Packets_s": 1.0,       # Puisqu'il s'agit d'un seul paquet
            "Fwd_Packets_s": 1.0,        # Même raison
            "Min_Packet_Length": float(pkt_length),
            "Packet_Length_Mean": float(pkt_length),
            "Average_Packet_Size": float(pkt_length),
            "Avg_Fwd_Segment_Size": float(pkt_length)
        }

        print("Données envoyées :", data)

        # Envoi des données à l'API
        try:
            response = requests.post(API_URL, json=data, timeout=5)
            print("Réponse API:", response.json())
        except Exception as e:
            print("Erreur lors de l'envoi:", e)

def capture_traffic():
    print("Capture en cours... (Appuyez sur Ctrl+C pour arrêter)")
    #sniff(filter="ip", prn=process_packet, store=0)
    sniff(iface="Wi-Fi", prn=lambda pkt: pkt.summary(), store=0, promisc=True)

if __name__ == "__main__":
    capture_traffic()"""

"""from scapy.all import sniff, IP
import requests

# URL de ton API Flask
API_URL = "http://127.0.0.1:8800/analyze_traffic"

def process_packet(packet):
    if IP in packet:
        # Extraction des informations du paquet
        source_ip = packet[IP].src
        protocol = packet[IP].proto
        pkt_length = len(packet)

        # Création des données envoyées à l'API
        data = {
            "Source_IP": source_ip,
            "Protocol": float(protocol),
            "Fwd_Packet_Length_Max": float(pkt_length),
            "Fwd_Packet_Length_Min": float(pkt_length),
            "Fwd_Packet_Length_Mean": float(pkt_length),
            "Flow_Packets_s": 1.0,
            "Fwd_Packets_s": 1.0,
            "Min_Packet_Length": float(pkt_length),
            "Packet_Length_Mean": float(pkt_length),
            "Average_Packet_Size": float(pkt_length),
            "Avg_Fwd_Segment_Size": float(pkt_length)
        }

        print("📤 Données envoyées :", data)

        # Envoi des données à l'API
        try:
            response = requests.post(API_URL, json=data, timeout=5)
            print("✅ Réponse API:", response.json())
        except Exception as e:
            print("❌ Erreur lors de l'envoi:", e)

def capture_traffic():
    print("📡 Capture en cours... (Appuyez sur Ctrl+C pour arrêter)")
    sniff(iface="Wi-Fi", prn=process_packet, store=0, promisc=True)

if __name__ == "__main__":
    capture_traffic()"""

from scapy.all import sniff, IP
import requests

# URL de ton API Flask
API_URL = "http://127.0.0.1:8800/analyze_traffic"

# Plages IP privées à exclure (garde seulement le trafic d'Internet)
PRIVATE_IP_RANGES = ["192.168.", "10.", "172.16.", "127.", "169.254."]

def is_public_ip(ip):
    """ Vérifie si une adresse IP est publique """
    return not any(ip.startswith(prefix) for prefix in PRIVATE_IP_RANGES)

def process_packet(packet):
    if IP in packet:
        source_ip = packet[IP].src
        destination_ip = packet[IP].dst
        protocol = packet[IP].proto
        pkt_length = len(packet)

        # Filtrer uniquement le trafic venant d'Internet
        if is_public_ip(source_ip) and not is_public_ip(destination_ip):
            data = {
                "Source_IP": source_ip,
                "Destination_IP": destination_ip,
                "Protocol": float(protocol),
                "Packet_Length": float(pkt_length),

                # ✅ Ajout des champs attendus par l'API
                "Fwd_Packet_Length_Max": float(pkt_length),
                "Fwd_Packet_Length_Min": float(pkt_length),
                "Fwd_Packet_Length_Mean": float(pkt_length),
                "Flow_Packets_s": 1.0,
                "Fwd_Packets_s": 1.0,
                "Min_Packet_Length": float(pkt_length),
                "Packet_Length_Mean": float(pkt_length),
                "Average_Packet_Size": float(pkt_length),
                "Avg_Fwd_Segment_Size": float(pkt_length)
            }

            print("📤 Données envoyées :", data)

            # Envoi des données à l'API
            try:
                response = requests.post(API_URL, json=data, timeout=5)
                print("✅ Réponse API:", response.json())
            except Exception as e:
                print("❌ Erreur lors de l'envoi:", e)

def capture_traffic():
    print("📡 Capture du trafic Internet en cours... (Appuyez sur Ctrl+C pour arrêter)")
    sniff(iface="Wi-Fi", prn=process_packet, store=0, promisc=True)

if __name__ == "__main__":
    capture_traffic()
