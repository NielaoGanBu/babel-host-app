#!/usr/bin/env bash
# Boots the "babel_phone" Android emulator if it is not running and starts the
# app on it with hot reload (press r to reload, R to restart, q to quit).
#
# The server address comes from env.dev.json (gitignored):
#   {"APP_ENV": "dev", "BABEL_SERVER": "https://your-site.example.com"}
set -euo pipefail
cd "$(dirname "$0")/.."

export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
export PATH="$HOME/development/flutter/bin:/opt/homebrew/opt/rustup/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
avd="${BABEL_AVD:-babel_phone}"

if [[ ! -f env.dev.json ]]; then
  echo 'env.dev.json is missing; create it with {"APP_ENV": "dev", "BABEL_SERVER": "https://..."}' >&2
  exit 1
fi

device="$(adb devices | awk '/^emulator-[0-9]+\tdevice$/ {print $1; exit}')"
if [[ -z "$device" ]]; then
  echo "Starting emulator ${avd}..."
  nohup emulator -avd "${avd}" -no-snapshot-save -no-boot-anim >/tmp/babel-emulator.log 2>&1 &
  adb wait-for-device
  until [[ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]; do sleep 2; done
  device="$(adb devices | awk '/^emulator-[0-9]+\tdevice$/ {print $1; exit}')"
fi

exec flutter run -d "$device" --dart-define-from-file=env.dev.json "$@"
