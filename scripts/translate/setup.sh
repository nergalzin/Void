#!/usr/bin/env bash
# Installs the offline translator: a private Python environment plus Argos language packages.
# Usage: setup.sh [language codes...]   (default: pb = Brazilian Portuguese; pt = European; English is always included)
# The network is used only here, once, to download the packages. Nothing is installed system-wide.
set -e
DIR="${VOID_TRANSLATE_DIR:-$HOME/.local/share/void/translate}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LANGS=("$@"); [ ${#LANGS[@]} -eq 0 ] && LANGS=(pb)
mkdir -p "$DIR"
if [ ! -x "$DIR/venv/bin/python" ]; then
    echo "Creating the private Python environment in $DIR/venv ..."
    if command -v uv >/dev/null 2>&1; then
        uv venv -q --python 3.12 "$DIR/venv"
        uv pip install -q -p "$DIR/venv/bin/python" ctranslate2 sentencepiece langdetect numpy pillow
    else
        python3 -m venv "$DIR/venv"
        "$DIR/venv/bin/pip" install -q ctranslate2 sentencepiece langdetect numpy pillow
    fi
fi
VOID_TRANSLATE_DIR="$DIR" "$DIR/venv/bin/python" "$HERE/translate.py" install "${LANGS[@]}"
echo
echo "Done. Offline translator ready (languages: en ${LANGS[*]})."
