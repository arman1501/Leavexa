#!/bin/bash
# Run once: puts Leavexa in ~/Desktop/leavexa with your own files, then starts it.
# Nothing in Downloads is deleted.
set -Eeo pipefail

stop() { echo; echo "STOPPED: $1"; exit 1; }

# Prints the first of these files that exists
first() { for path in "$@"; do if [ -f "$path" ]; then echo "$path"; return; fi; done; }

main() {
  trap 'stop "the step above did not work."' ERR
  here="$(cd "$(dirname "$0")" && pwd -P)"
  desktop="$HOME/Desktop/leavexa"
  old="$HOME/Downloads/leavexa-backend"
  oldApp="$HOME/Downloads/leavexa-app"
  save="$HOME/leavexa-backup/before-desktop-$(date +%Y%m%d-%H%M%S)"
  export PATH="$PATH:/usr/local/mysql/bin:/opt/homebrew/bin:/usr/local/bin"
  [ -f "$here/pubspec.yaml" ] && [ -d "$here/backend" ] || stop "this folder is not complete. Unzip leavexa.zip again."

  echo "1. Bringing your own files"
  for name in .env serviceAccountKey.json; do
    [ -f "$here/backend/$name" ] && continue
    found="$(first "$desktop/backend/$name" "$old/$name" "$old-old/$name" "$HOME"/leavexa-backup/*/leavexa-backend/"$name")"
    [ -n "$found" ] || stop "$name was not found in $old."
    cp "$found" "$here/backend/$name"
    chmod 600 "$here/backend/$name"
    echo "   $name"
  done
  for name in android/app/google-services.json lib/firebase_options.dart; do
    found="$(first "$desktop/$name" "$oldApp/$name")"
    # Only when it belongs to the same Firebase app
    if [ -n "$found" ] && [ ! "$found" -ef "$here/$name" ] && grep -q "1:73712036420:android:2db6ce88ec2f0d418cea11" "$found"; then
      cp "$found" "$here/$name"
    fi
  done
  uploads="$old/uploads"
  [ ! -d "$desktop/backend/uploads" ] || uploads="$desktop/backend/uploads"
  if [ -d "$uploads" ] && [ ! "$uploads" -ef "$here/backend/uploads" ]; then
    mkdir -p "$here/backend/uploads"
    cp -R "$uploads/." "$here/backend/uploads/"
    echo "   photos and documents"
  fi

  echo "2. Installing the backend packages"
  cd "$here/backend"
  if [ ! -d node_modules ]; then
    if [ -d "$old/node_modules" ] && cmp -s package-lock.json "$old/package-lock.json"; then
      cp -R "$old/node_modules" node_modules
    else
      npm ci --no-fund --no-audit
    fi
  fi

  echo "3. Saving a backup of the database"
  setting() { node -p "require('dotenv').config({ quiet: true }).parsed.$1 || ''"; }
  export MYSQL_PWD="$(setting DB_PASSWORD)"
  login=(-h "$(setting DB_HOST)" -P "$(setting DB_PORT)" -u "$(setting DB_USER)")
  mysql "${login[@]}" -e "USE leavexa" || stop "MySQL is off or the password in backend/.env is wrong. Open System Settings > MySQL, press Start, then run this again."
  mkdir -p "$save"
  mysqldump "${login[@]}" --set-gtid-purged=OFF --single-transaction leavexa > "$save/leavexa.sql"
  grep -q "Dump completed" "$save/leavexa.sql"
  columns="$(mysql "${login[@]}" -N -e "SHOW COLUMNS FROM leavexa.leave_requests LIKE 'joining_date'")"
  [ -n "$columns" ] || mysql "${login[@]}" < database/migrations/002_joining_date.sql
  mysql "${login[@]}" < database/migrations/003_remove_sample_phones.sql

  echo "4. Putting the folder on the Desktop"
  cd "$HOME"
  if [ ! "$here" -ef "$desktop" ]; then
    # An older leavexa folder is kept in the backup
    [ ! -e "$desktop" ] || mv "$desktop" "$save/leavexa-desktop"
    mv "$here" "$desktop"
  fi

  # The key must not be uploaded when iCloud keeps the Desktop
  if [ -e "$HOME/Library/Mobile Documents/com~apple~CloudDocs/Desktop" ]; then
    mkdir -p "$HOME/.leavexa"
    chmod 700 "$HOME/.leavexa"
    for name in .env serviceAccountKey.json; do
      [ ! -L "$desktop/backend/$name" ] || continue
      mv "$desktop/backend/$name" "$HOME/.leavexa/$name"
      ln -s "$HOME/.leavexa/$name" "$desktop/backend/$name"
    done
    echo "   iCloud keeps your Desktop, so the two secret files stay in ~/.leavexa"
  fi

  # The old ways to start open the new folder now
  for file in "$HOME/Desktop/Leavexa.command" "$HOME/leavexa-start.sh"; do
    [ ! -f "$file" ] || mv "$file" "$save/"
    printf '#!/bin/bash\nbash "$HOME/Desktop/leavexa/start.sh"\n' > "$file"
    chmod +x "$file"
  done

  echo
  echo "DONE. Leavexa is in $desktop"
  echo "Next time double click Leavexa.command on the Desktop."
  echo
  exec bash "$desktop/start.sh"
}

main "$@"
