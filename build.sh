#!/usr/bin/env bash
# Baut OpenDTU-OnBattery im Docker-Container.
#
# Nutzung:
#   ./build.sh [environment]          z.B. ./build.sh generic_esp32s3_usb
#   ./build.sh --list                 verfügbare Environments anzeigen
#
# Optionale Umgebungsvariablen:
#   SRC=/pfad/zum/repo                Quellcode (Standard: aktuelles Verzeichnis)
#   FLASH_PORT=/dev/ttyUSB0           nach dem Bauen direkt per USB flashen
#   NODE_MAJOR=22                     andere Node-Version fürs Image
#   REBUILD=1                         Docker-Image neu bauen
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$(cd "${SRC:-$PWD}" && pwd)"
IMAGE="opendtu-onbattery-build"
CACHE_DIR="${CACHE_DIR:-$HOME/.cache/opendtu-build}"
ENV_NAME="${1:-generic_esp32s3_usb}"

if [[ ! -f "$SRC/platformio.ini" || ! -d "$SRC/webapp" ]]; then
    echo "Fehler: $SRC sieht nicht wie das OpenDTU-OnBattery-Repo aus." >&2
    echo "Im Repo-Ordner starten oder SRC=/pfad/zum/repo setzen." >&2
    exit 1
fi

# Image bauen (nur wenn nötig)
if [[ "${REBUILD:-0}" == "1" ]] || ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    echo ">> Baue Docker-Image $IMAGE ..."
    docker build --build-arg NODE_MAJOR="${NODE_MAJOR:-24}" -t "$IMAGE" "$SCRIPT_DIR"
fi

mkdir -p "$CACHE_DIR/home"

DOCKER_ARGS=(
    --rm
    --user "$(id -u):$(id -g)"
    -v "$SRC":/src
    -v "$CACHE_DIR":/cache
)
[[ -t 0 && -t 1 ]] && DOCKER_ARGS+=(-it)

run() { docker run "${DOCKER_ARGS[@]}" "$IMAGE" bash -c "$1"; }

if [[ "$ENV_NAME" == "--list" ]]; then
    run "grep -oP '^\[env:\K[^\]]+' platformio.ini"
    exit 0
fi

PIO_CMD="pio run -e $ENV_NAME"
if [[ -n "${FLASH_PORT:-}" ]]; then
    [[ -e "$FLASH_PORT" ]] || { echo "Fehler: $FLASH_PORT existiert nicht." >&2; exit 1; }
    DOCKER_ARGS+=(--device "$FLASH_PORT" --group-add "$(stat -c %g "$FLASH_PORT")")
    PIO_CMD+=" -t upload --upload-port $FLASH_PORT"
fi

echo ">> Baue WebApp und Firmware für '$ENV_NAME' ..."
run "set -e
     yarn --cwd webapp install --frozen-lockfile
     yarn --cwd webapp build
     $PIO_CMD"

# Ergebnisse einsammeln
OUT="$SRC/.pio/build/$ENV_NAME"
DIST="$SRC/dist"
mkdir -p "$DIST"
cp "$OUT/firmware.bin" "$DIST/opendtu-onbattery-$ENV_NAME.bin"
[[ -f "$OUT/firmware.factory.bin" ]] && \
    cp "$OUT/firmware.factory.bin" "$DIST/opendtu-onbattery-$ENV_NAME.factory.bin"

echo
echo ">> Fertig. Dateien in $DIST:"
ls -lh "$DIST" | grep "$ENV_NAME"
echo "   .bin          -> OTA-Update über die Weboberfläche"
echo "   .factory.bin  -> Erstinstallation per USB (Offset 0x0)"
