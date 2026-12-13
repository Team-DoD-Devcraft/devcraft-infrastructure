#!/usr/bin/env sh
set -eu

if [ ! -f ".env" ]; then
  echo "Missing .env file. Copy .env.example to .env and configure your URIs first."
  exit 1
fi

docker compose -f compose.yaml --env-file .env up --build -d
docker compose -f compose.yaml ps
