#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ ! -x .build/release/micguard ]; then
  printf 'Build MicGuard first: swift build -c release\n'
  exit 1
fi
exec .build/release/micguard menu
