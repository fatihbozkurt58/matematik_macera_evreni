#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
umask 077
signing_backup="$(mktemp -d)"
trap 'rm -rf -- "$signing_backup"' EXIT

for name in play-upload.p12 key.properties; do
  if [[ -e "android/$name" || -L "android/$name" ]]; then
    printf 'Existing signing file: android/%s\n' "$name" >&2
    exit 1
  fi
done

gcloud secrets versions access 1 \
  --project=matematik-evreni-dev \
  --secret=matematik-android-play-upload \
  --out-file="$signing_backup/upload.tgz"

for name in play-upload.p12 key.properties; do
  tar -xzOf "$signing_backup/upload.tgz" "$name" > "$signing_backup/$name"
  test -s "$signing_backup/$name"
done

# Exclusive creation protects any signing files installed while the backup was downloading.
set -C
cat "$signing_backup/play-upload.p12" > android/play-upload.p12
if ! cat "$signing_backup/key.properties" > android/key.properties; then
  rm -- android/play-upload.p12
  exit 1
fi
printf 'Android signing files restored.\n'
