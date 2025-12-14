FROM python:3.10-slim

# Définir le dossier de travail
WORKDIR /app

# Copier les dépendances
COPY requirements.txt .

# Installer iptables (blocage OS) et dépendances Python, puis nettoyer
RUN apt-get update && \
    apt-get install -y --no-install-recommends iptables && \
    pip install --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Copier les modèles ML
COPY models/ ./models/

# Copier ton code
COPY . .

# Exposer le port Flask
EXPOSE 8088

# Lancer avec Gunicorn en production
# - 1 worker, 4 threads: plus sûr avec TensorFlow
CMD ["gunicorn", "APIFlask:app", "-b", "0.0.0.0:8088", "--workers", "1", "--threads", "4", "--timeout", "120"]
