#!/bin/bash
# Configura swap comprimida em RAM (zram + zstd).
# Os arquivos ficam em system/zram/ e são copiados para /etc (stow só cuida do $HOME).

set -e

GREEN='\033[0;32m'
NC='\033[0m'

cd "$(dirname "$0")"

echo -e "${GREEN}==> Configuring zram...${NC}"

sudo pacman -S --needed --noconfirm zram-generator

sudo install -Dm644 system/zram/etc/systemd/zram-generator.conf /etc/systemd/zram-generator.conf
sudo install -Dm644 system/zram/etc/sysctl.d/99-zram.conf /etc/sysctl.d/99-zram.conf

# Aplica sem precisar reiniciar
sudo sysctl --system > /dev/null
sudo systemctl daemon-reload
sudo systemctl restart systemd-zram-setup@zram0.service
sudo systemctl start dev-zram0.swap

zramctl
echo -e "${GREEN}==> zram configured!${NC}"
