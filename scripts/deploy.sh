#!/bin/bash
# ============================================
# CoreChat - Docker Deployment Script
# ============================================
# Run this on your server after cloning the repo
set -e

echo "🚀 CoreChat Deployment"
echo "======================"

# Check if .env exists
if [ ! -f .env ]; then
  echo "❌ .env file not found!"
  echo "   Copy docker/env.production.example to .env and fill in the values:"
  echo "   cp docker/env.production.example .env"
  echo "   nano .env"
  exit 1
fi

# Check SECRET_KEY_BASE
if grep -q "CHANGE_ME" .env; then
  echo "❌ Please update .env with your actual values (still has CHANGE_ME placeholders)"
  exit 1
fi

echo "✅ .env found"

# Generate SSL certs with Let's Encrypt (if not already done)
if [ ! -f docker/ssl/fullchain.pem ]; then
  echo "📜 Generating self-signed SSL certs (replace with Let's Encrypt later)..."
  mkdir -p docker/ssl
  openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout docker/ssl/privkey.pem \
    -out docker/ssl/fullchain.pem \
    -subj "/CN=localhost" 2>/dev/null
  echo "✅ Self-signed certs created (replace with real certs for production)"
fi

echo ""
echo "🐳 Building Docker images..."
docker compose -f docker-compose.production.yaml build --no-cache

echo ""
echo "🚀 Starting services..."
docker compose -f docker-compose.production.yaml up -d

echo ""
echo "⏳ Waiting for database..."
sleep 10

echo ""
echo "🗄️ Setting up database..."
docker compose -f docker-compose.production.yaml exec rails bundle exec rails db:setup || true

echo ""
echo "🌱 Seeding data..."
docker compose -f docker-compose.production.yaml exec rails bundle exec rails db:seed || true

echo ""
echo "✅ CoreChat is running!"
echo "   HTTP:  http://localhost"
echo "   HTTPS: https://localhost"
echo ""
echo "📋 Useful commands:"
echo "   docker compose -f docker-compose.production.yaml logs -f rails"
echo "   docker compose -f docker-compose.production.yaml ps"
echo "   docker compose -f docker-compose.production.yaml down"
