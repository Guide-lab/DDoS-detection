"""
Génère du trafic de test pour alimenter les métriques Prometheus/Grafana.
- Envoie 30 requêtes avec des IP sources différentes.
- 15 requêtes sur /ingress_check (GET) pour stimuler les compteurs de rate-limit/signature.
- 15 requêtes sur /analyze_traffic (POST) avec des features pour stimuler les métriques modèle.

Dépendances : uniquement la bibliothèque standard (urllib).
Usage :
  python scripts/send_traffic_metrics.py \
    --api-url http://localhost:8088 \
    --token super-secret-token
"""

import argparse
import json
import random
import time
import urllib.error
import urllib.request
from typing import Dict, List


def gen_ip_list(n: int) -> List[str]:
    """Génère n adresses IPv4 pseudo-aléatoires hors plages privées classiques."""
    ips = []
    for _ in range(n):
        # Plage publique générique (évite 10.x, 172.16/12, 192.168)
        octets = [
            random.randint(11, 223),
            random.randint(0, 255),
            random.randint(0, 255),
            random.randint(1, 254),
        ]
        ips.append(".".join(str(o) for o in octets))
    return ips


def make_payload(ip: str, attack: bool) -> Dict:
    """
    Construit un payload avec les 10 features attendues.
    - attack=True : valeurs plus extrêmes pour déclencher des détections.
    - attack=False : valeurs modérées pour simuler du trafic normal.
    """
    if attack:
        return {
            "Source_IP": ip,
            "Protocol": 6,  # TCP
            "Fwd_Packet_Length_Max": 1400,
            "Fwd_Packet_Length_Min": 0,
            "Fwd_Packet_Length_Mean": 900,
            "Flow_Packets_s": 25000,
            "Fwd_Packets_s": 20000,
            "Min_Packet_Length": 0,
            "Packet_Length_Mean": 850,
            "Down_Up_Ratio": 50,
            "Average_Packet_Size": 800,
            "Avg_Fwd_Segment_Size": 750,
            "SimillarHTTP": 0.9,
        }
    return {
        "Source_IP": ip,
        "Protocol": 6,  # TCP
        "Fwd_Packet_Length_Max": 1200,
        "Fwd_Packet_Length_Min": 40,
        "Fwd_Packet_Length_Mean": 300,
        "Flow_Packets_s": 120,
        "Fwd_Packets_s": 90,
        "Min_Packet_Length": 40,
        "Packet_Length_Mean": 280,
        "Down_Up_Ratio": 1.2,
        "Average_Packet_Size": 300,
        "Avg_Fwd_Segment_Size": 150,
        "SimillarHTTP": 0.05,
    }


def http_get(url: str, headers: Dict) -> None:
    req = urllib.request.Request(url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            resp.read()  # on ignore la réponse, on veut juste générer du trafic
    except urllib.error.HTTPError as e:
        # On ignore les 4xx/5xx pour continuer le flot de trafic
        print(f"[GET] {url} -> HTTP {e.code}")
    except Exception as e:
        print(f"[GET] {url} -> erreur {e}")


def http_post_json(url: str, payload: Dict, headers: Dict) -> None:
    data = json.dumps(payload).encode("utf-8")
    req_headers = headers.copy()
    req_headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=req_headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            resp.read()
    except urllib.error.HTTPError as e:
        print(f"[POST] {url} -> HTTP {e.code}")
    except Exception as e:
        print(f"[POST] {url} -> erreur {e}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--api-url", default="http://localhost:8088", help="Base URL de l'API (ex: http://localhost:8088 ou http://localhost)")
    parser.add_argument("--token", required=True, help="Bearer token pour l'API")
    parser.add_argument("--sleep", type=float, default=0.2, help="Pause entre requêtes (secondes)")
    args = parser.parse_args()

    api_base = args.api_url.rstrip("/")
    ingress_url = f"{api_base}/ingress_check"
    analyze_url = f"{api_base}/analyze_traffic"

    # 30 IP au total (15 normales, 15 attaques en alternance)
    ips = gen_ip_list(30)
    # + 20 IP dédiées aux attaques pour s'assurer d'alimenter les métriques d'attaque
    attack_ips_extra = gen_ip_list(20)

    # Trafic mixte (normal/attaque alterné)
    for i, ip in enumerate(ips):
        headers = {
            "Authorization": f"Bearer {args.token}",
            "X-Forwarded-For": ip,  # pour que l'API voie l'IP simulée
        }

        # 1) Appel GET sur /ingress_check
        http_get(ingress_url, headers=headers)

        # 2) Appel POST sur /analyze_traffic (alternance normal/attaque)
        is_attack = (i % 2 == 1)  # attaques sur les indices impairs
        payload = make_payload(ip, attack=is_attack)
        http_post_json(analyze_url, payload, headers=headers)

        time.sleep(args.sleep)

    # Rafale d'attaques supplémentaires (20 IP distinctes)
    for ip in attack_ips_extra:
        headers = {
            "Authorization": f"Bearer {args.token}",
            "X-Forwarded-For": ip,
        }
        http_get(ingress_url, headers=headers)
        payload = make_payload(ip, attack=True)
        http_post_json(analyze_url, payload, headers=headers)
        time.sleep(args.sleep)

    print("Trafic de test envoyé : 30 IP mixtes + 20 IP attaques supplémentaires.")


if __name__ == "__main__":
    main()

