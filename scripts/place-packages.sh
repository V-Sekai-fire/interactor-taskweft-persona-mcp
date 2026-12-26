#!/bin/sh
# Place the pinned git packages as path packages, as lake-manifest.json
# lists them. Revs come from lakefile.lean / lake-manifest.json.
set -e
mkdir -p .lake/packages
for spec in \
  "persona https://github.com/V-Sekai-fire/interactor-taskweft-persona c2e8975fc644e51c0f2763496bf75ed8408c144a" \
  "plausible https://github.com/leanprover-community/plausible 118aa17ee84656b8bd727fef7c458ee8c833385c" \
  "plausible-witness-dag https://github.com/V-Sekai-fire/plausible-witness-dag f18818941e8914b110f85ec330889a4785c01bf1"; do
  set -- $spec
  if [ ! -d ".lake/packages/$1" ]; then
    git clone -q --depth 1 "$2" ".lake/packages/$1"
    git -C ".lake/packages/$1" fetch -q --depth 1 origin "$3"
    git -C ".lake/packages/$1" checkout -q "$3"
  fi
done
chmod -R u+w .lake
python3 - <<'PY'
import json
m = json.load(open("lake-manifest.json"))
for p in m["packages"]:
    if p["type"] == "git":
        for k in ("url", "rev", "inputRev", "subDir"):
            p.pop(k, None)
        p["type"] = "path"
        p["dir"] = ".lake/packages/" + p["name"].strip("\u00ab\u00bb")
json.dump(m, open("lake-manifest.json", "w"), indent=1)
PY
