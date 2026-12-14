#!/usr/bin/env bash

set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$project_root"

flutter pub get
flutter analyze
flutter test
npm run sync-materials
flutter build apk --release \
  --dart-define=STEM_MATERIALS_URL=https://themichelangelo.github.io/tardis/

mkdir -p web/downloads
cp build/app/outputs/flutter-apk/app-release.apk \
  web/downloads/stem-laboratory.apk

flutter build web --release --base-href /tardis/
mkdir -p build/web/src
cp -R public/src/. build/web/src/
find build/web/src -type f \( -name '*.tex' -o -name '.DS_Store' \) -delete
cp build/web/index.html build/web/404.html
touch build/web/.nojekyll

printf 'Android repository artifact: %s\n' \
  "$project_root/web/downloads/stem-laboratory.apk"
printf 'Android build artifact: %s\n' \
  "$project_root/build/app/outputs/flutter-apk/app-release.apk"
printf 'Web build: %s\n' "$project_root/build/web"
