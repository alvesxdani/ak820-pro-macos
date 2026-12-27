#!/bin/bash
# Monta dist/AK820 Pro.app.
#   --install  também copia para /Applications
#   --dmg      em vez disso, cria um DMG para compartilhar, sem a animação da AJAZZ
set -euo pipefail
cd "$(dirname "$0")/.."

mode="${1:-}"
case "$mode" in
    ""|--install|--dmg) ;;
    *) echo "Uso: $0 [--install | --dmg]" >&2; exit 1 ;;
esac

build=(swift build -c release --arch arm64 --arch x86_64)
"${build[@]}" --product AK820App
bin="$("${build[@]}" --show-bin-path)"

mkdir -p dist
staging="$(mktemp -d dist/build.XXXXXX)"
trap 'rm -rf "$staging"' EXIT
app="$staging/AK820 Pro.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
# O strip tira os símbolos de depuração, que contêm os caminhos das pastas deste Mac.
strip -S -x -o "$app/Contents/MacOS/AK820App" "$bin/AK820App"
cp Packaging/Info.plist "$app/Contents/"
cp Packaging/AppIcon.icns "$app/Contents/Resources/"
cp -R Packaging/en.lproj Packaging/pt-BR.lproj "$app/Contents/Resources/"
if [[ "$mode" != "--dmg" ]]; then
    cp Sources/AK820App/Resources/oficial.gif "$app/Contents/Resources/"
fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"

if [[ "$mode" == "--dmg" ]]; then
    version="$(plutil -extract CFBundleShortVersionString raw Packaging/Info.plist)"
    dmg="dist/AK820-Pro-$version.dmg"
    chmod 755 "$staging" # o mktemp cria só para o dono
    ln -s /Applications "$staging/Applications"
    cp "Packaging/Como abrir - How to open.txt" "$staging/"
    hdiutil create -quiet -ov -fs HFS+ -format UDZO -volname "AK820 Pro" -srcfolder "$staging" "$dmg"
    echo "Pronto: $dmg"
    exit
fi

# Troca a versão anterior só depois que a nova ficou pronta.
rm -rf "dist/AK820 Pro.app"
mv "$app" dist/
echo "Pronto: dist/AK820 Pro.app"

if [[ "$mode" == "--install" ]]; then
    rm -rf "/Applications/AK820 Pro.app"
    ditto "dist/AK820 Pro.app" "/Applications/AK820 Pro.app"
    echo "Instalado em /Applications/AK820 Pro.app"
fi
