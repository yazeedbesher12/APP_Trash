#!/usr/bin/env bash

set -u

KIOSK_URL="http://127.0.0.1:4173"

until curl --silent --fail "$KIOSK_URL" >/dev/null; do
  sleep 1
done

while true; do
  chromium "$KIOSK_URL" \
    --kiosk \
    --start-maximized \
    --noerrdialogs \
    --disable-infobars \
    --no-first-run \
    --disable-session-crashed-bubble \
    --disable-features=TranslateUI \
    --overscroll-history-navigation=0 \
    --touch-events=enabled

  sleep 2
done
