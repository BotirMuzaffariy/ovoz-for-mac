#!/bin/bash
# Builds build/Ovoz.app and installs it to ~/Applications. With --no-install: only builds it.
set -euo pipefail
cd "$(dirname "$0")"
TINYASR=../tinyasr
APP=build/Ovoz.app
export PATH="$(brew --prefix rustup)/bin:$PATH" MACOSX_DEPLOYMENT_TARGET=14.0

# The speech recognition library and its models, next to this folder.
TINYASR_COMMIT=70dc7786290e6481693242ab9f296b6e446576e1
if [ ! -d "$TINYASR" ]; then
    git init -q "$TINYASR"
    git -C "$TINYASR" remote add origin https://github.com/dkaraush/tinyasr.git
    git -C "$TINYASR" sparse-checkout set --no-cone '/*' '!/models/*' '!/web/' \
        /models/uz.tzf.gz /models/en-ru-uk.tzf.gz /models/silero_vad.onnx.gz
    git -C "$TINYASR" fetch -q --depth 1 --filter=blob:none origin "$TINYASR_COMMIT"
    git -C "$TINYASR" checkout -q FETCH_HEAD
fi

(cd "$TINYASR" && cargo build --release --features c-api)
mkdir -p Models
for m in uz.tzf en-ru-uk.tzf silero_vad.onnx; do
    [ -f "Models/$m" ] || gunzip -c "$TINYASR/models/$m.gz" > "Models/$m"
done
swift build -c release

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Ovoz "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"
cp -R Models LICENSE "$APP/Contents/Resources/"
# A stable identity keeps the macOS permissions after a rebuild; ad-hoc ("-") loses them.
IDENTITY=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
codesign --force --sign "${IDENTITY:--}" "$APP"

[ "${1:-}" = --no-install ] && exit

pkill -x Ovoz || true
mkdir -p ~/Applications
rm -rf ~/Applications/Ovoz.app
cp -R "$APP" ~/Applications/
echo "Installed: ~/Applications/Ovoz.app"
