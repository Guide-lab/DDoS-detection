import joblib
import pandas as pd
from tensorflow.keras.models import load_model

features = ['Protocol','Fwd_Packet_Length_Max','Fwd_Packet_Length_Min','Fwd_Packet_Length_Mean','Flow_Packets_s','Fwd_Packets_s','Min_Packet_Length','Packet_Length_Mean','Average_Packet_Size','Avg_Fwd_Segment_Size']

def check(name, data):
    df = pd.DataFrame([data])[features]
    arr = df.values.astype(float)
    scaled_scaler = scaler.transform(arr)
    scaled_pipeline = pipeline[:-1].transform(arr)
    pred_scaler = model.predict(scaled_scaler.reshape((1, scaled_scaler.shape[1], 1)), verbose=0)
    pred_pipeline = model.predict(scaled_pipeline.reshape((1, scaled_pipeline.shape[1], 1)), verbose=0)
    print(name)
    print('  scaler values:', scaled_scaler)
    print('  pipeline values:', scaled_pipeline)
    print('  pred scaler:', pred_scaler)
    print('  pred pipeline:', pred_pipeline)

scaler = joblib.load('Scalers1.pkl')
pipeline = joblib.load('pipeline_corrige.pkl')
model = load_model('mon_modele_cnn_leaky_relu_corrige.h5')

attack = {
    'Protocol': 17,
    'Fwd_Packet_Length_Max': 1400,
    'Fwd_Packet_Length_Min': 0,
    'Fwd_Packet_Length_Mean': 900,
    'Flow_Packets_s': 25000,
    'Fwd_Packets_s': 21000,
    'Min_Packet_Length': 0,
    'Packet_Length_Mean': 850,
    'Average_Packet_Size': 800,
    'Avg_Fwd_Segment_Size': 750
}

normal = {
    'Protocol': 6,
    'Fwd_Packet_Length_Max': 1200,
    'Fwd_Packet_Length_Min': 40,
    'Fwd_Packet_Length_Mean': 300,
    'Flow_Packets_s': 120,
    'Fwd_Packets_s': 80,
    'Min_Packet_Length': 40,
    'Packet_Length_Mean': 280,
    'Average_Packet_Size': 300,
    'Avg_Fwd_Segment_Size': 150
}

check('attack', attack)
check('normal', normal)
