#!/bin/bash
set -euo pipefail
if [[ $# != 1 ]]; then
    echo "Usage: $0 '/path/to/Open Lightform.app'" >&2
    exit 2
fi
python3 - "$1" <<'PY'
import json
from pathlib import Path
import subprocess
import sys

resources = Path(sys.argv[1]) / "Contents" / "Resources"
for table in ("Localizable", "InfoPlist"):
    translations = {}
    for language in ("de", "en"):
        path = resources / f"{language}.lproj" / f"{table}.strings"
        subprocess.run(["plutil", "-lint", str(path)], check=True)
        translations[language] = json.loads(subprocess.check_output(
            ["plutil", "-convert", "json", "-o", "-", str(path)]
        ))
    german, english = translations["de"], translations["en"]
    if not german or german.keys() != english.keys():
        raise SystemExit(f"{table}: mismatched translation keys: {sorted(german.keys() ^ english.keys())}")
    if not any(german[key] != english[key] for key in german):
        raise SystemExit(f"{table}: no localized values differ")
    print(f"{table}: {len(german)} matching German and English keys")
PY
