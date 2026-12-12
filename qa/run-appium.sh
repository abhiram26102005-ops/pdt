#!/usr/bin/env bash
set -eu
adb shell wm size 720x1600
adb shell wm density 320
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
export NODE_PATH="$PWD/qa-tools/node_modules"
(cd qa-tools && node_modules/.bin/appium --address 127.0.0.1 --port 4723) > appium.log 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for i in {1..30}; do
  if curl -fsS http://127.0.0.1:4723/status >/dev/null 2>&1; then break; fi
  sleep 1
done
curl -fsS http://127.0.0.1:4723/status >/dev/null || { cat appium.log; exit 1; }
node app/appium-test/appium.test.cjs appium-results.json