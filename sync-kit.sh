#!/usr/bin/env bash
# Maintainer helper: copy the deployment kit into images/kit/ before building the images.
set -e; cd "$(dirname "$0")"
rm -rf images/kit && mkdir -p images/kit
cp -r docker-compose.yml docker-compose.gpu.yml docker-compose.node.yml docker-compose.node-gpu.yml docker-compose.apptainer.yml docker-compose.node-apptainer.yml Caddyfile monitoring branding .env.example install.sh manage.sh README.md CHANGELOG.md LICENSE docs images/kit/
echo "images/kit/ updated"
