#!/usr/bin/env bash

set -euo pipefail

APP_DIR="${HOME}/wisbin-kiosk"
CURRENT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
AUTOSTART_FILE="${HOME}/.config/labwc/autostart"

if [[ "$CURRENT_DIR" != "$APP_DIR" ]]; then
  echo "ضع مجلد المشروع في: $APP_DIR"
  echo "المجلد الحالي هو: $CURRENT_DIR"
  exit 1
fi

sudo apt update
sudo apt install -y nodejs npm chromium curl

cd "$APP_DIR"
npm install
npm run build

chmod +x "$APP_DIR/scripts/wisbin-kiosk.sh"
mkdir -p "$HOME/.config/systemd/user" "$HOME/.config/labwc"
cp "$APP_DIR/systemd/wisbin-web.service" "$HOME/.config/systemd/user/wisbin-web.service"

systemctl --user daemon-reload
systemctl --user enable --now wisbin-web.service

touch "$AUTOSTART_FILE"
if ! grep -Fq "$APP_DIR/scripts/wisbin-kiosk.sh" "$AUTOSTART_FILE"; then
  printf '\n%s &\n' "$APP_DIR/scripts/wisbin-kiosk.sh" >> "$AUTOSTART_FILE"
fi

echo
echo "تم تجهيز WISBIN. فعّل Desktop Auto Login وأوقف Screen Blanking ثم أعد التشغيل."
