#!/bin/bash
# Nettoyer images et conteneurs inutiles
docker system prune -af

# Rebuild et lancement
docker compose build --no-cache
docker compose up -d