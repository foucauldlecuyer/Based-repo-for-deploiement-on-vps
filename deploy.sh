#!/usr/bin/env bash
# Déploie l'API sur le serveur : récupère main, reconstruit, relance, vérifie.

# Arrêt à la première erreur, sur une variable non définie ou dans un pipe
set -euo pipefail

# Les accolades obligent bash à lire tout le script avant de l'exécuter :
# si le git pull modifie ce fichier, l'exécution en cours n'est pas perturbée.
{
  # On se place dans le dossier du script, quel que soit l'endroit d'où on le lance
  cd "$(dirname "$0")"

  # Sans .env, l'application ne peut pas démarrer
  if [ ! -f .env ]; then
    echo "Erreur : fichier .env absent dans $(pwd)"
    exit 1
  fi

  # Récupère main. --ff-only refuse si le code local a divergé,
  # et git refuse de lui-même s'il écraserait une modification locale.
  git pull --ff-only origin main

  # On construit avant de relancer : si le build échoue, le script s'arrête
  # et l'ancienne version continue de tourner.
  docker compose build

  # Relance uniquement les containers de ce projet
  docker compose up -d

  # default.conf est monté en volume : on recrée nginx pour qu'il relise le fichier
  docker compose up -d --force-recreate --no-deps nginx

  # Vérifie que l'API répond (30 essais, toutes les 2 secondes)
  for i in $(seq 1 30); do
    if curl -fs -o /dev/null http://127.0.0.1:7700/categories; then
      echo "Déploiement réussi"

      # Supprime les anciennes images inutilisées, sans toucher aux volumes (la base)
      docker image prune -f
      exit 0
    fi
    sleep 2
  done

  # L'API ne répond pas : on affiche les logs et on sort en erreur
  echo "Erreur : l'API ne répond pas"
  docker compose logs --tail 50 api nginx
  exit 1
}
