
from pydantic import BaseModel
import numpy as np
import pandas as pd
import os
import platform
import subprocess
import shutil
import json
import logging
import time
import re
from collections import defaultdict, deque
from flask import Flask, request, jsonify, Response
from tensorflow.keras.models import load_model
import joblib
from flask_cors import CORS
from functools import wraps

# --- CONFIGURATION ---
API_TOKEN = os.environ.get("API_TOKEN", "super-secret-token")
IP_FILE = "ips_bloquees.json"
PRED_THRESHOLD = float(os.environ.get("PRED_THRESHOLD", "0.5"))
PROBA_IS_BENIGN = os.environ.get("PROBA_IS_BENIGN", "true").lower() in ("1", "true", "yes")
MODEL_PATH = os.environ.get("CNN_MODEL_PATH", "models/mon_modele_cnn_leaky_relu_corrige111.h5")
# On ignore le scaler picklé (incompatible avec les nouvelles features) et on utilise
# uniquement la normalisation manuelle via FEATURE_MIN_MAX.
SCALER_PATH = None

# --- LOGGING ---
logging.basicConfig(level=logging.INFO, format='%(asctime)s [%(levelname)s] %(message)s')
logging.info(f"Config: PRED_THRESHOLD={PRED_THRESHOLD}, PROBA_IS_BENIGN={PROBA_IS_BENIGN}")

# --- CHARGEMENT DU MODELE CNN ---
modele = load_model(MODEL_PATH)
scaler = None  # on n'utilise plus le scaler picklé

# --- FLASK SETUP ---
app = Flask(__name__)
CORS(app)

# --- METRICS PROMETHEUS ---
from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST

REQUESTS_TOTAL = Counter(
    "ddos_requests_total",
    "Total des requêtes par endpoint et issue",
    ["endpoint", "issue"]
)

BLOCKS_TOTAL = Counter(
    "ddos_blocks_total",
    "Total des blocages par raison",
    ["reason"]
)

ATTACKS_TOTAL = Counter(
    "ddos_attacks_total",
    "Total des attaques détectées"
)

PROB_HIST = Histogram(
    "ddos_prediction_probability",
    "Distribution des probabilités de prédiction",
    buckets=[0.0,0.1,0.2,0.3,0.4,0.5,0.6,0.7,0.8,0.9,1.0]
)

REQUESTS_BY_IP = Counter(
    "ddos_requests_by_ip_total",
    "Total des requêtes reçues par IP source",
    ["ip"]
)

ATTACKS_BY_IP = Counter(
    "ddos_attacks_by_ip_total",
    "Total des attaques détectées par IP",
    ["ip"]
)

BLOCKS_BY_IP = Counter(
    "ddos_blocks_by_ip_total",
    "Total des blocages par IP",
    ["ip"]
)

# --- PERSISTENCE IP ---
if os.path.exists(IP_FILE):
    with open(IP_FILE, "r") as f:
        IP_BLOQUEES = set(json.load(f))
else:
    IP_BLOQUEES = set()

def sauvegarder_ip():
    with open(IP_FILE, "w") as f:
        json.dump(list(IP_BLOQUEES), f)

# --- FEATURES ---
FEATURES = [
    "Fwd_Packet_Length_Max",
    "Fwd_Packet_Length_Min",
    "Fwd_Packet_Length_Mean",
    "Flow_Packets_s",
    "Min_Packet_Length",
    "Packet_Length_Mean",
    "Down_Up_Ratio",
    "Average_Packet_Size",
    "Avg_Fwd_Segment_Size",
    "SimillarHTTP",
]

# Min / Max observés (Notebook Untitled1 -> describe())
FEATURE_MIN_MAX = {
    "Fwd_Packet_Length_Max": (0.0, 1876.0),
    "Fwd_Packet_Length_Min": (0.0, 1472.0),
    "Fwd_Packet_Length_Mean": (0.0, 1472.0),
    "Flow_Packets_s": (0.0, 2_000_000.0),  # Valeurs extrêmes -> cap à 2M
    "Min_Packet_Length": (0.0, 1472.0),
    "Packet_Length_Mean": (0.0, 1472.0),
    "Down_Up_Ratio": (0.0, 1000.0),       # Valeurs à ajuster selon vos données
    "Average_Packet_Size": (0.0, 2208.0),
    "Avg_Fwd_Segment_Size": (0.0, 1472.0),
    "SimillarHTTP": (0.0, 1.0),
}

# --- VALIDATION DES DONNEES ---
class DonneesEntrer(BaseModel):
    Source_IP: str
    Protocol: float
    Fwd_Packet_Length_Max: float
    Fwd_Packet_Length_Min: float
    Fwd_Packet_Length_Mean: float
    Flow_Packets_s: float
    Fwd_Packets_s: float
    Min_Packet_Length: float
    Packet_Length_Mean: float
    Average_Packet_Size: float
    Avg_Fwd_Segment_Size: float
    Down_Up_Ratio: float
    SimillarHTTP: float

# --- DECORATOR TOKEN ---
def require_token(f):
    from flask import request
    from functools import wraps
    @wraps(f)
    def decorated(*args, **kwargs):
        token = request.headers.get("Authorization")
        if token != f"Bearer {API_TOKEN}":
            return jsonify({"error": "Unauthorized"}), 401
        return f(*args, **kwargs)
    return decorated

# --- PREPROCESS ---
def preprocess_input(df):
    if df.isnull().any().any():
        raise ValueError("Des valeurs manquantes sont détectées dans les données d'entrée.")
    return df[FEATURES]

def normalize_features(df: pd.DataFrame) -> pd.DataFrame:
    """Normalise les features en suivant les bornes min / max du notebook.
    Permet de reproduire la mise à l'échelle MinMax sur les données brutes."""
    df_norm = df.copy()
    for feature, (min_val, max_val) in FEATURE_MIN_MAX.items():
        if feature not in df_norm.columns:
            continue
        values = df_norm[feature].astype(float)
        clipped = np.clip(values, min_val, max_val)
        if max_val == min_val:
            df_norm[feature] = 0.0
        else:
            df_norm[feature] = (clipped - min_val) / (max_val - min_val)
    return df_norm

# --- BLOQUER IP ---
def bloquer_ip(ip):
    os_type = platform.system()
    if os_type == "Linux":
        # Vérifie la présence d'iptables dans l'image pour éviter les erreurs FileNotFoundError
        if shutil.which("iptables") is None:
            logging.warning(f"[SECURITE] iptables indisponible dans l'environnement; blocage non appliqué pour {ip}")
            return
        commande = ["iptables", "-A", "INPUT", "-s", ip, "-j", "DROP"]
    elif os_type == "Windows":
        commande = ["netsh", "advfirewall", "firewall", "add", "rule",
                    f"name=Block_{ip}", "dir=in", "action=block", f"remoteip={ip}"]
    else:
        logging.warning(f"OS non supporté : {os_type}")
        return
    try:
        subprocess.run(commande, check=True)
        logging.info(f"[ALERTE] IP {ip} bloquée !")
    except Exception as e:
        logging.error(f"[ERREUR] Impossible de bloquer l'IP {ip}: {e}")

# --- ROUTES ---
@app.route("/", methods=["GET"])
def accueil():
    REQUESTS_TOTAL.labels(endpoint="/", issue="ok").inc()
    return jsonify({"message": "Bienvenue sur l'API de prédiction pour la détection d'attaque"})

# --- OUTILS D'ENTREE / INGRESS ---
# Mémoire simple en RAM pour le rate-limiting (fenêtre glissante)
REQUETES_PAR_IP = defaultdict(deque)  # ip -> deque[timestamps]
FENETRE_SECONDES = 60
SEUIL_REQUETES = 120  # max requêtes autorisées par ip et par minute

SIGNAUX_SUSPECTS = [
    r"(?:\bunion\b|\bdrop\b|\binsert\b|\bselect\b).*?\bfrom\b",  # SQLi simple
    r"\bor\s+1=1\b",
    r"\.\./\.\./",  # Path traversal
    r"<script[\s>]|onerror=|onload=|javascript:",  # XSS
    r"\bpasswd\b|/etc/|/windows/system32",
    r"(?:\bwget\b|\bcurl\b)\s+http",
]

def get_client_ip():
    # Respecte les proxys/reverse-proxy si présents
    xff = request.headers.get("X-Forwarded-For")
    if xff:
        return xff.split(",")[0].strip()
    return request.remote_addr or "unknown"

def mise_a_jour_rate_limit(ip: str) -> bool:
    maintenant = time.time()
    file_temps = REQUETES_PAR_IP[ip]
    file_temps.append(maintenant)
    # Purge ancienne fenêtre
    limite = maintenant - FENETRE_SECONDES
    while file_temps and file_temps[0] < limite:
        file_temps.popleft()
    return len(file_temps) > SEUIL_REQUETES

def est_suspect_contenu(contenu: str) -> bool:
    if not contenu:
        return False
    for motif in SIGNAUX_SUSPECTS:
        if re.search(motif, contenu, flags=re.IGNORECASE | re.DOTALL):
            return True
    return False

def run_model_on_features(donnees: 'DonneesEntrer') -> dict:
    source_ip = donnees.Source_IP
    donnees_df = pd.DataFrame([donnees.dict()])
    donnees_df = donnees_df.drop(columns=["Source_IP"])  # pas une feature
    donnees_df = preprocess_input(donnees_df)
    # Normalisation simple sans scaler/pipeline scikit-learn
    donnees_scaled = normalize_features(donnees_df).to_numpy()
    pred_input = np.expand_dims(donnees_scaled, axis=-1)
    predictions = modele.predict(pred_input)
    probabilities = predictions[:, 0]
    # Construire la sortie demandée
    features_dict = {k: float(donnees.dict()[k]) for k in donnees.dict() if k in FEATURES}
    prediction_proba = float(probabilities[0])
    # Ici la proba est celle de la classe BENIGN (trafic normal).
    # On considère une attaque si cette probabilité est très faible (en dessous du seuil).
    is_attack = prediction_proba <= PRED_THRESHOLD
    prediction_label = "attaque_DDoS" if is_attack else "trafic_normal"
    PROB_HIST.observe(prediction_proba)
    REQUESTS_TOTAL.labels(endpoint="model", issue=prediction_label).inc()
    # Blocage si attaque détectée
    if prediction_label == "attaque_DDoS":
        IP_BLOQUEES.add(source_ip)
        sauvegarder_ip()
        bloquer_ip(source_ip)
        ATTACKS_TOTAL.inc()
        ATTACKS_BY_IP.labels(ip=source_ip).inc()
        BLOCKS_BY_IP.labels(ip=source_ip).inc()
        # Compter aussi le blocage côté modèle pour alimenter "Blocks by Reason"
        BLOCKS_TOTAL.labels(reason="model").inc()
    return {
        "resultats": features_dict,
        "prediction": prediction_label,
        "probabilite": prediction_proba
    }


def run_xgb_on_features(donnees: 'DonneesEntrer') -> dict:
    """Second avis XGBoost désactivé pour le moment."""
    raise RuntimeError("XGBoost désactivé dans cette version de l'API")

@app.route('/analyze_traffic', methods=['POST'])
@require_token
def analyze_traffic():
    if not request.json:
        REQUESTS_TOTAL.labels(endpoint="/analyze_traffic", issue="bad_request").inc()
        return jsonify({"erreur": "Aucun JSON fourni"}), 400
    try:
        donnees = DonneesEntrer(**request.json)
        source_ip = donnees.Source_IP

        # Compter la requête par IP
        REQUESTS_BY_IP.labels(ip=source_ip).inc()

        if source_ip in IP_BLOQUEES:
            REQUESTS_TOTAL.labels(endpoint="/analyze_traffic", issue="blocked").inc()
            return jsonify({"message": f"L'IP {source_ip} est bloquée et ne peut plus envoyer de trafic."})

        sortie = run_model_on_features(donnees)
        REQUESTS_TOTAL.labels(endpoint="/analyze_traffic", issue="ok").inc()
        return jsonify(sortie)

    except Exception as e:
        logging.error(f"Erreur API : {e}")
        REQUESTS_TOTAL.labels(endpoint="/analyze_traffic", issue="error").inc()
        return jsonify({"erreur": str(e)}), 400

@app.route('/ingress_check', methods=['GET', 'POST'])
def ingress_check():
    ip_client = get_client_ip()
    REQUESTS_BY_IP.labels(ip=ip_client).inc()
    if ip_client in IP_BLOQUEES:
        REQUESTS_TOTAL.labels(endpoint="/ingress_check", issue="blocked").inc()
        return jsonify({"message": f"L'IP {ip_client} est bloquée et ne peut plus envoyer de trafic."}), 403

    # Rate limiting basique
    depassement = mise_a_jour_rate_limit(ip_client)
    if depassement:
        IP_BLOQUEES.add(ip_client)
        sauvegarder_ip()
        bloquer_ip(ip_client)
        BLOCKS_TOTAL.labels(reason="rate_limit").inc()
        REQUESTS_TOTAL.labels(endpoint="/ingress_check", issue="rate_limited").inc()
        return jsonify({"message": f"Rate limit dépassé. IP {ip_client} bloquée."}), 429

    # Analyse de contenu simple (query, headers, body)
    corps = None
    try:
        if request.is_json:
            corps = json.dumps(request.get_json(silent=True) or {})
        else:
            corps = request.get_data(as_text=True) or ""
    except Exception:
        corps = ""

    ensemble_texte = "\n".join([
        request.path or "",
        request.query_string.decode(errors='ignore') if request.query_string else "",
        json.dumps(dict(request.headers), ensure_ascii=False),
        corps or ""
    ])

    if est_suspect_contenu(ensemble_texte):
        IP_BLOQUEES.add(ip_client)
        sauvegarder_ip()
        bloquer_ip(ip_client)
        BLOCKS_TOTAL.labels(reason="signature").inc()
        REQUESTS_TOTAL.labels(endpoint="/ingress_check", issue="signature_block").inc()
        return jsonify({
            "message": f"Requête suspecte détectée depuis {ip_client}. IP bloquée.",
            "details": {"path": request.path}
        }), 403

    # Si l'appelant fournit déjà les features requises, on peut déclencher le modèle.
    if request.method == 'POST' and request.is_json:
        payload = request.get_json(silent=True) or {}
        # Injecter Source_IP si absent
        payload.setdefault("Source_IP", ip_client)
        # Vérifier que toutes les features sont présentes
        if all(k in payload for k in [
            "Protocol", "Fwd_Packet_Length_Max", "Fwd_Packet_Length_Min", "Fwd_Packet_Length_Mean",
            "Flow_Packets_s", "Fwd_Packets_s", "Min_Packet_Length", "Packet_Length_Mean",
            "Average_Packet_Size", "Avg_Fwd_Segment_Size"]):
            try:
                donnees = DonneesEntrer(**payload)
                sortie = run_model_on_features(donnees)
                REQUESTS_TOTAL.labels(endpoint="/ingress_check", issue="ok_model").inc()
                return jsonify(sortie)
            except Exception as e:
                logging.warning(f"Echec analyse modele via /ingress_check: {e}")
                # Ne pas échouer l'endpoint pour autant; répondre OK simple

    return jsonify({
        "message": "OK",
        "source_ip": ip_client,
        "note": "Aucune signature suspecte détectée et limites respectées."
    })

@app.route('/metrics', methods=['GET'])
def metrics():
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)


@app.route('/analyze_xgb', methods=['POST'])
@require_token
def analyze_xgb():
    return jsonify({"erreur": "XGBoost désactivé temporairement"}), 503

# --- LANCEMENT ---
if __name__ == "__main__":
    app.run(host="0.0.0.0", debug=True, port=8088)






