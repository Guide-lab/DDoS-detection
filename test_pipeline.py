import joblib
import numpy as np
import pandas as pd

# Charger la pipeline (adapter le chemin si besoin)
pipeline = joblib.load("pipeline_10featurs.pkl")
print("Pipeline chargée :", pipeline)

# Exemple de payload (attaque)
attack_payload = {
    "Fwd_Packet_Length_Max": 1400,
    "Fwd_Packet_Length_Min": 0,
    "Fwd_Packet_Length_Mean": 900,
    "Flow_Packets_s": 25000,
    "Min_Packet_Length": 0,
    "Packet_Length_Mean": 850,
    "Down_Up_Ratio": 50,
    "Average_Packet_Size": 800,
    "Avg_Fwd_Segment_Size": 750,
    "SimillarHTTP": 0.9,
}

# Exemple de payload (normal)
normal_payload = {
    "Fwd_Packet_Length_Max": 1200,
    "Fwd_Packet_Length_Min": 40,
    "Fwd_Packet_Length_Mean": 300,
    "Flow_Packets_s": 120,
    "Min_Packet_Length": 40,
    "Packet_Length_Mean": 280,
    "Down_Up_Ratio": 1.2,
    "Average_Packet_Size": 300,
    "Avg_Fwd_Segment_Size": 150,
    "SimillarHTTP": 0.05,
}

for name, payload in [("Attack", attack_payload), ("Normal", normal_payload)]:
    df = pd.DataFrame([payload])
    transformed = pipeline.transform(df)
    print(f"\n{name} payload → forme: {transformed.shape}")
    print(transformed)