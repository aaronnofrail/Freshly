#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p ../web/public
flutter build web \
  --release \
  --base-href /mobile-preview/ \
  --output ../web/public/mobile-preview
