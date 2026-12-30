#!/usr/bin/env bash
# Builds Cornice for Windows, on Windows, macOS or Linux. Needs the .NET 10 SDK.
#   scripts/build-windows.sh              # build/windows/Cornice-win-x64.zip
#   scripts/build-windows.sh win-arm64
set -euo pipefail
cd "$(dirname "$0")/.."
RID="${1:-win-x64}"; OUT="build/windows/$RID/Cornice"
rm -rf "build/windows/$RID" "build/windows/Cornice-$RID.zip"
dotnet publish windows/src/App/Cornice.csproj -c Release -r "$RID" --self-contained true -p:PublishSingleFile=true \
  -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true -p:DebugType=none -o "$OUT" -v quiet --nologo
cd "build/windows/$RID"
if command -v zip >/dev/null; then zip -qr "../Cornice-$RID.zip" Cornice; else powershell -NoProfile -Command "Compress-Archive Cornice ../Cornice-$RID.zip"; fi
ls -l "../Cornice-$RID.zip"
