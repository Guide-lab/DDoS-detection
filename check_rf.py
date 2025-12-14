import joblib
import pandas as pd

features = ['Protocol','Fwd_Packet_Length_Max','Fwd_Packet_Length_Min','Fwd_Packet_Length_Mean','Flow_Packets_s','Fwd_Packets_s','Min_Packet_Length','Packet_Length_Mean','Average_Packet_Size','Avg_Fwd_Segment_Size']

pipeline = joblib.load('pipeline_corrige.pkl')

samples = {
    'normal': {'Protocol':6,'Fwd_Packet_Length_Max':1200,'Fwd_Packet_Length_Min':40,'Fwd_Packet_Length_Mean':300,'Flow_Packets_s':120,'Fwd_Packets_s':80,'Min_Packet_Length':40,'Packet_Length_Mean':280,'Average_Packet_Size':300,'Avg_Fwd_Segment_Size':150},
    'attack': {'Protocol':17,'Fwd_Packet_Length_Max':1400,'Fwd_Packet_Length_Min':0,'Fwd_Packet_Length_Mean':900,'Flow_Packets_s':25000,'Fwd_Packets_s':21000,'Min_Packet_Length':0,'Packet_Length_Mean':850,'Average_Packet_Size':800,'Avg_Fwd_Segment_Size':750}
}

for name, data in samples.items():
    df = pd.DataFrame([data])[features]
    probs = pipeline.predict_proba(df)
    pred = pipeline.predict(df)
    print(name, 'pred=', pred, 'proba=', probs)
