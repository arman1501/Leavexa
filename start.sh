#!/bin/bash
# Starts the backend, then opens the app on a phone or the emulator.
here="$(cd "$(dirname "$0")" && pwd -P)"
log="$HOME/leavexa-backend.log"
properties="$HOME/Downloads/leavexa-app/android/local.properties"
[ ! -f "$here/android/local.properties" ] || properties="$here/android/local.properties"
property() { sed -n "s/^$1=//p" "$properties" 2>/dev/null; }
sdk="$(property sdk.dir)"
sdk="${sdk:-$HOME/Library/Android/sdk}"
export PATH="$PATH:$(property flutter.sdk)/bin:$sdk/platform-tools:$sdk/emulator:/opt/homebrew/bin:/usr/local/bin"

stop() { echo; echo "STOPPED: $1"; exit 1; }
answers() { curl -s -o /dev/null http://localhost:3000/api; }

[ -f "$here/backend/.env" ] || stop "run setup.sh first."
for tool in node flutter adb emulator; do
  command -v "$tool" > /dev/null || stop "$tool was not found on this Mac."
done

echo "1. Starting the backend"
for id in $(lsof -ti tcp:3000 -sTCP:LISTEN); do
  # Only a Leavexa backend is stopped, never another program
  lsof -a -p "$id" -d cwd -Fn | grep -q "leavexa.*backend" || stop "another program uses port 3000."
  kill "$id"
done
sleep 1
cd "$here/backend"
npm run --silent db:check || stop "MySQL is off or the password in backend/.env is wrong. Open System Settings > MySQL and press Start."
nohup node src/server.js > "$log" 2>&1 &
for _ in 1 2 3 4 5 6 7 8 9 10; do answers && break; sleep 1; done
answers || { tail -5 "$log"; stop "the backend did not start."; }

echo "2. Looking for a phone or the emulator"
device() { adb devices | awk '$2 == "device" { print $1 }' | grep "$@" | head -1; }
phone="$(device -v '^emulator-')"
if [ -z "$phone" ] && [ -z "$(device '^emulator-')" ]; then
  name="$(emulator -list-avds | grep -v ' ' | head -1)"
  [ -n "$name" ] || stop "no phone is connected and Android Studio has no emulator."
  nohup emulator -avd "$name" > /dev/null 2>&1 &
  echo "   opening the emulator, please wait"
  for _ in $(seq 90); do
    [ "$(adb -e shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
    sleep 2
  done
fi

echo "3. Opening the app"
cd "$here"
if [ -n "$phone" ]; then
  adb -s "$phone" reverse tcp:3000 tcp:3000
  flutter run -d "$phone" --dart-define=API_URL=http://localhost:3000/api
else
  emulator="$(device '^emulator-')"
  [ -n "$emulator" ] || stop "the emulator did not open. Open it in Android Studio, then try again."
  flutter run -d "$emulator"
fi
