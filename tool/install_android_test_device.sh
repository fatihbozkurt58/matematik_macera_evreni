#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: bash tool/install_android_test_device.sh <adb-device-id>" >&2
  exit 2
fi

cd "$(dirname "${BASH_SOURCE[0]}")/.."
device="$1"
package="com.fatihbozkurt.matematik.dev"

adb -s "$device" get-state | grep -qx device

.fvm/flutter_sdk/bin/flutter pub get --enforce-lockfile
.fvm/flutter_sdk/bin/flutter build apk --debug --flavor dev --no-pub \
  --dart-define=ENABLE_DEV_TEST_ACCOUNTS=true -t lib/main.dart

adb -s "$device" install -r build/app/outputs/flutter-apk/app-dev-debug.apk
adb -s "$device" shell am start -W -n "$package/com.fatihbozkurt.matematik.MainActivity"
