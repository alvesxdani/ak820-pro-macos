#!/bin/bash
# Monta dist/AK820 Pro.app. Com --install, também copia para /Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product AK820App
bin="$(swift build -c release --show-bin-path)"

mkdir -p dist
staging="$(mktemp -d dist/build.XXXXXX)"
app="$staging/AK820 Pro.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/AK820App" "$app/Contents/MacOS/"
cp Packaging/Info.plist "$app/Contents/"
cp Packaging/AppIcon.icns Sources/AK820App/Resources/oficial.gif "$app/Contents/Resources/"
cp -R Packaging/en.lproj Packaging/pt-BR.lproj "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"

# Troca a versão anterior só depois que a nova ficou pronta.
rm -rf "dist/AK820 Pro.app"
mv "$app" dist/
rmdir "$staging"
echo "Pronto: dist/AK820 Pro.app"

if [[ "${1:-}" == "--install" ]]; then
    rm -rf "/Applications/AK820 Pro.app"
    ditto "dist/AK820 Pro.app" "/Applications/AK820 Pro.app"
    echo "Instalado em /Applications/AK820 Pro.app"
fi
