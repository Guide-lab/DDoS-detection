import joblib

pipeline = joblib.load('pipeline_10featurs.pkl')
scaler = joblib.load('Scalers1.pkl')

pipe_scaler = pipeline.named_steps['scaler']
print('pipeline scaler data_min_:', pipe_scaler.data_min_)
print('pipeline scaler data_max_:', pipe_scaler.data_max_)
print('pipeline scaler scale_:', pipe_scaler.scale_)

print('scaler1 data_min_:', getattr(scaler, 'data_min_', None))
print('scaler1 data_max_:', getattr(scaler, 'data_max_', None))
print('scaler1 scale_:', getattr(scaler, 'scale_', None))
