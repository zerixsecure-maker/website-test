#!/usr/bin/env bash
# Builds the company profile PDF from the website's own components, styles and data.
# Usage: bash tools/profile/build.sh   (needs Chrome + python3 playwright; output: zerix-company-profile.pdf)
set -euo pipefail
SRC="$(cd "$(dirname "$0")/../.." && pwd)"; WORK=/tmp/pfbuild; FONTS=/tmp/fonts
rm -rf "$WORK"; mkdir -p "$WORK"
( cd "$SRC" && tar --exclude=node_modules --exclude=dist --exclude=.git --exclude=.astro -cf - . ) | tar -xf - -C "$WORK"
ln -s "$SRC/node_modules" "$WORK/node_modules"
mkdir -p "$FONTS" "$WORK/public/fonts"
[ -d "$FONTS/node_modules/@fontsource/space-grotesk" ] || ( cd "$FONTS" && npm i --silent --no-audit --no-fund @fontsource/space-grotesk @fontsource/ibm-plex-sans @fontsource/ibm-plex-mono )
F="$FONTS/node_modules/@fontsource"
for w in 500 600 700; do cp "$F/space-grotesk/files/space-grotesk-latin-$w-normal.woff2" "$WORK/public/fonts/sg-$w.woff2"; done
for w in 400 500; do cp "$F/ibm-plex-sans/files/ibm-plex-sans-latin-$w-normal.woff2" "$WORK/public/fonts/ps-$w.woff2"; cp "$F/ibm-plex-mono/files/ibm-plex-mono-latin-$w-normal.woff2" "$WORK/public/fonts/pm-$w.woff2"; done
cp "$SRC/tools/profile/Detail.astro" "$WORK/src/components/PfDetail.astro"
cp "$SRC/tools/profile/profile.astro" "$WORK/src/pages/profile-print.astro"
( cd "$WORK" && npx astro build >/dev/null && (npx astro preview --port 4399 >/tmp/pf-prev.log 2>&1 & echo $! >/tmp/pf.pid) )
sleep 4
python3 -I - <<PY
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
    pg = b.new_context(viewport={"width": 1123, "height": 794}, reduced_motion="reduce").new_page()
    pg.goto("http://localhost:4399/profile-print/", wait_until="networkidle"); pg.wait_for_timeout(1500)
    pg.evaluate("document.fonts.ready")
    pg.pdf(path="$SRC/zerix-company-profile.pdf", prefer_css_page_size=True, print_background=True)
PY
kill "$(cat /tmp/pf.pid)" 2>/dev/null || true; pkill -f "astro preview --port 4399" || true
echo "Wrote $SRC/zerix-company-profile.pdf"
