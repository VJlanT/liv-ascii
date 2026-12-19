#!/usr/bin/env bash
# Tests for the logo system:
#   converter + watcher  (~/.local/lib/living-ascii/logo-convert, logo-convert.path)
#   palette              (~/.local/lib/living-ascii/logo-palette, __logo_apply_palette)
#   fish commands        (__liv_logo_name, __liv_logo_next, __liv_logo_prev, __liv_logo_drop, __liv_logo_browse)
#   recovery             (logo-undo, logo-restore)
# Uses only zz-t-* names, removes everything it creates (Trash entries included),
# and puts back the rotation position and last-drop record afterwards.
# Test photos are generated with ffmpeg, so this runs on any machine where
# fastfetch-ascii-art-terminal-theme is installed (run ./install.sh first).
# the folders as this computer has them (liv settings; ~/Images in French...)
SET=~/.local/lib/living-ascii/settings
IN=$($SET get photos_in)
export WALLS=$($SET get wallpapers_dir)
DONE=$IN/done
FAILED=$IN/failed
OUT=~/.config/fastfetch/logos
TRASH=~/.local/share/Trash
HERE="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# the internal programs (off the PATH since liv): reachable by name here, for the tests
export PATH="$HOME/.local/lib/living-ascii:$PATH"
CHECK="$HERE/sgrcheck.py"
FIX=$(mktemp -d)
ffmpeg -loglevel error -f lavfi -i testsrc2=size=236x236 -frames:v 1 "$FIX/square.jpg"
ffmpeg -loglevel error -f lavfi -i testsrc2=size=720x890 -frames:v 1 "$FIX/tall.jpg"
ffmpeg -loglevel error -f lavfi -i testsrc2=size=1000x1000 -frames:v 1 -q:v 2 "$FIX/big.jpg"
SQUARE=$FIX/square.jpg             # 236x236 -> 40 rows
TALL=$FIX/tall.jpg                 # 720x890: 49 rows at 80 columns, so narrowed to fit 45
BIG=$FIX/big.jpg                   # 1000x1000, used for slow and truncated copies
COLOURED_LOGO=$OUT/zz-t-fixture.txt
python3 -I - "$SQUARE" "$COLOURED_LOGO" <<'EOF'
import importlib.machinery, os, sys
m = importlib.machinery.SourceFileLoader("lc", os.path.expanduser("~/.local/lib/living-ascii/logo-convert")).load_module()
open(sys.argv[2], "w", encoding="utf-8").write("\n".join(m.convert(sys.argv[1])) + "\n")
EOF
# liv stop turns off the watchers these tests rely on (a new photo converted by itself...)
if python3 -c 'import json,os,sys; sys.exit(0 if json.load(open(os.path.expanduser("~/.local/state/logo-wall/state.json"))).get("stopped") else 1)' 2>/dev/null; then
  echo "liv-ascii is stopped (liv stop): the tests need it running. liv start, then run them again."
  exit 1
fi
PASS=0; FAIL=0
ok()   { echo "PASS  $1"; PASS=$((PASS+1)); }
bad()  { echo "FAIL  $1  -- $2"; FAIL=$((FAIL+1)); }
strip(){ sed 's/\x1b\[[0-9;]*m//g' "$1"; }
waitfor(){ timeout "${2:-30}" bash -c "until $1; do sleep 0.5; done"; }
ffish(){ COLUMNS=80 fish -c "$1"; }

# --- save user state, always restore it -------------------------------------
SAVE=$(mktemp -d)
for s in fastfetch-logo-index fastfetch-logo-current-name logo-last-drop; do
  [ -f ~/.cache/$s ] && cp ~/.cache/$s "$SAVE/$s"
done
cleanup(){
  rm -f "$IN"/zz-t-* "$DONE"/zz-t-* "$FAILED"/zz-t-* "$OUT"/zz-t-* "$WALLS"/zz-t-*
  rmdir "$FAILED" 2>/dev/null
  # the wallpaper watcher may still be drawing a test logo: let it finish, then tidy
  sleep 2; rm -f "$WALLS"/zz-t-* ~/.local/share/fastfetch-ascii-art-terminal-theme/live/zz-t-*
  python3 -c 'import json,os,sys; p=os.path.expanduser("~/.local/share/fastfetch-ascii-art-terminal-theme/desktop.json")
if os.path.exists(p):
    d=json.load(open(p)); d={k:{n:t for n,t in v.items() if not n.startswith("zz-t-")} for k,v in d.items()}; json.dump(d,open(p,"w"),indent=1,sort_keys=True)' 
  for i in "$TRASH"/info/zz-t-*.trashinfo; do [ -e "$i" ] || continue; b=$(basename "$i" .trashinfo); rm -f "$TRASH/files/$b" "$i"; done
}
restore_state(){
  cleanup
  for s in fastfetch-logo-index fastfetch-logo-current-name logo-last-drop; do
    if [ -f "$SAVE/$s" ]; then cp "$SAVE/$s" ~/.cache/$s; else rm -f ~/.cache/$s; fi
  done
  rm -rf "$SAVE" "$FIX"
}
trap restore_state EXIT
rm -f "$IN"/zz-t-* "$DONE"/zz-t-* "$FAILED"/zz-t-*

for f in "$SQUARE" "$TALL" "$BIG" "$COLOURED_LOGO"; do
  [ -f "$f" ] || { echo "could not create test file: $f"; exit 1; }
done

echo "== converter and watcher"
systemctl --user is-active --quiet logo-convert.path && ok "watcher active" || bad "watcher active" "path unit not active"

cp "$SQUARE" "$IN/zz-t-single.jpg"
if waitfor "[ -f $DONE/zz-t-single.jpg ]"; then
  f=$OUT/zz-t-single.txt
  rows=$(strip "$f" | wc -l); cols=$(strip "$f" | awk '{if(length($0)>m)m=length($0)}END{print m}')
  esc=$(grep -c $'\x1b\[38;2' "$f")
  [ "$rows" = 40 ] && [ "$cols" = 80 ] && [ "$esc" -gt 0 ] && [ ! -e "$IN/zz-t-single.jpg" ] \
    && ok "single photo -> 80x40 coloured logo, photo moved" || bad "single photo" "rows=$rows cols=$cols colourlines=$esc"
else bad "single photo" "not processed within 30s"; fi

cp "$TALL" "$IN/zz-t-tall.jpg"
if waitfor "[ -f $DONE/zz-t-tall.jpg ]"; then
  rows=$(strip "$OUT/zz-t-tall.txt" | wc -l)
  cols=$(strip "$OUT/zz-t-tall.txt" | awk '{if(length($0)>m)m=length($0)}END{print m}')
  [ "$rows" -le 45 ] && [ "$rows" -ge 43 ] && [ "$cols" -lt 80 ] && ok "tall photo -> narrowed to ${cols}x${rows}, fits in 45 rows" || bad "tall photo" "${cols}x${rows}"
else bad "tall photo" "not processed"; fi

cp "$SQUARE" "$IN/zz-t-upper.JPEG"
waitfor "[ -f $DONE/zz-t-upper.JPEG ]" && [ -f "$OUT/zz-t-upper.txt" ] && ok "upper-case .JPEG accepted" || bad "upper-case .JPEG" "not processed"

# an animated GIF: a still logo, and its frames for the living wallpaper
G=$(mktemp -d)
ffmpeg -loglevel error -y -f lavfi -i "testsrc2=s=320x240:rate=10" -t 1.2 "$G/anim.gif"
head -c 3000 "$G/anim.gif" > "$G/half.gif"
python3 -I - "$G/anim.gif" "$G/half.gif" <<'EOF' && ok "GIF: a whole one is complete, a half-copied one is not; 12 frames of 0.1 s" || bad "GIF reading" "complete or delays wrong"
import importlib.machinery, os, sys
m = importlib.machinery.SourceFileLoader("lc", os.path.expanduser("~/.local/lib/living-ascii/logo-convert")).load_module()
d = m.gif_delays(sys.argv[1])
sys.exit(0 if m.gif_complete(sys.argv[1]) and not m.gif_complete(sys.argv[2]) and len(d) == 12 and all(abs(x - 0.1) < 1e-6 for x in d) else 1)
EOF
cp "$G/anim.gif" "$IN/zz-t-anim.gif"
LIVE=~/.local/share/fastfetch-ascii-art-terminal-theme/live
if waitfor "[ -f $DONE/zz-t-anim.gif ] && [ -f $OUT/zz-t-anim.txt ]" 30; then
  ok "GIF converted: photo in done/, a still logo"
  if waitfor "[ -f $LIVE/zz-t-anim.frames.jpg ] && [ -f $LIVE/zz-t-anim.json ]" 60; then
    python3 -I - "$LIVE/zz-t-anim.json" "$LIVE/zz-t-anim.frames.jpg" <<'EOF' && ok "GIF on the desktop: still PNG, and its 12 frames in a grid for the living wallpaper" || bad "GIF live data" "frames missing or wrong"
import json, subprocess, sys, os
d = json.load(open(sys.argv[1]))
f = d.get("frames") or {}
w, h = map(int, subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=width,height", "-of", "csv=p=0", sys.argv[2]],
                               capture_output=True, text=True).stdout.strip().split(",")[:2])
gc, gr = f.get("grid", [0, 0])
ok = \
     (len(f.get("dur", [])) == 12 and gc * gr >= 12 and w == gc * d["bw"] and h == gr * d["bh"]
      and d["photo"].endswith("zz-t-anim.frames.jpg") and d["still"].endswith("zz-t-anim.jpg")
      and os.path.exists(os.path.join(os.environ["WALLS"], "zz-t-anim.png")))
sys.exit(0 if ok else 1)
EOF
  else bad "GIF live data" "no frames after 60 s"; fi
else bad "GIF converted" "not processed"; fi
rm -rf "$G"

ffmpeg -loglevel error -y -i "$SQUARE" "$IN/zz-t-img.png"
cp "$SQUARE" "$IN/zz-t-trigger.jpg"
waitfor "[ -f $DONE/zz-t-trigger.jpg ]"
[ -f "$IN/zz-t-img.png" ] && [ ! -f "$OUT/zz-t-img.txt" ] && ok "PNG left alone" || bad "PNG ignored" "png was touched"

echo "not an image" > "$IN/zz-t-bad.jpg"
if waitfor "[ -f $FAILED/zz-t-bad.jpg ]" 45; then
  [ ! -f "$OUT/zz-t-bad.txt" ] && [ ! -f "$DONE/zz-t-bad.jpg" ] && [ ! -f "$IN/zz-t-bad.jpg" ] \
    && ok "corrupt file moved to failed/, no logo" || bad "corrupt file" "unexpected handling"
else bad "corrupt file" "not moved to failed/ within 45s"; fi
journalctl --user -u logo-convert.service --since "-2min" -o cat --no-pager | grep -q "failed zz-t-bad.jpg" \
  && ok "corrupt file logged as failed" || bad "corrupt file logged" "no 'failed' line in journal"

half=$(( $(stat -c %s "$BIG") / 2 ))
head -c "$half" "$BIG" > "$IN/zz-t-trunc.jpg"
waitfor "[ -f $FAILED/zz-t-trunc.jpg ]" 45 && [ ! -f "$OUT/zz-t-trunc.txt" ] \
  && ok "truncated JPEG moved to failed/, no logo" || bad "truncated JPEG" "made a logo or not moved"

cp "$SQUARE" "$IN/zz-t-dup.jpg"; waitfor "[ -f $DONE/zz-t-dup.jpg ]"
cp "$SQUARE" "$IN/zz-t-dup.jpg"; waitfor "[ -f $DONE/zz-t-dup-1.jpg ]"
n=$(ls "$OUT" | grep -c '^zz-t-dup')
[ "$n" = 1 ] && [ -f "$DONE/zz-t-dup-1.jpg" ] && ok "same name twice -> 1 logo, done/zz-t-dup-1.jpg" || bad "same name twice" "logos=$n"

for i in 1 2 3 4 5; do cp "$SQUARE" "$IN/zz-t-batch$i.jpg"; done
waitfor "[ \$(ls $DONE | grep -c zz-t-batch) -eq 5 ]" 60 && [ "$(ls "$OUT" | grep -c zz-t-batch)" = 5 ] \
  && ok "batch of 5 converted" || bad "batch of 5" "done=$(ls $DONE | grep -c zz-t-batch)"

size=$(stat -c %s "$BIG"); chunk=$(( size / 6 + 1 ))
( for i in 0 1 2 3 4 5; do dd if="$BIG" bs=$chunk skip=$i count=1 status=none; sleep 0.5; done ) > "$IN/zz-t-slow.jpg"
if waitfor "[ -f $DONE/zz-t-slow.jpg ]"; then
  cmp -s "$DONE/zz-t-slow.jpg" "$BIG" && [ "$(strip "$OUT/zz-t-slow.txt" | wc -l)" = 40 ] \
    && ok "slow copy (0.5 s pauses) converted from complete file" || bad "slow copy" "file or logo incomplete"
else bad "slow copy" "not processed"; fi

( dd if="$BIG" bs=$chunk count=1 status=none; sleep 2.5; dd if="$BIG" bs=$chunk skip=1 status=none ) > "$IN/zz-t-veryslow.jpg"
if waitfor "[ -f $DONE/zz-t-veryslow.jpg ]" 30; then
  python3 -I - "$OUT/zz-t-veryslow.txt" "$BIG" <<'EOF' && ok "very slow copy (2.5 s pause) converted from complete file" || bad "very slow copy" "logo made from a half-written file"
import importlib.machinery, os, sys
m = importlib.machinery.SourceFileLoader("lc", os.path.expanduser("~/.local/lib/living-ascii/logo-convert")).load_module()
got = open(sys.argv[1], encoding="utf-8").read().rstrip("\n").split("\n")
sys.exit(0 if got == m.convert(sys.argv[2]) else 1)
EOF
else bad "very slow copy" "not processed"; fi

f=$OUT/zz-t-single.txt; tmp=$(mktemp)
sed 's/\$/$$/g' "$f" > "$tmp"
fastfetch --logo "$tmp" --structure break --pipe 2>/dev/null > "$tmp.raw"
strip "$tmp.raw" | sed 's/ *$//' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}' > "$tmp.out"
diff -q <(strip "$f" | sed 's/ *$//') "$tmp.out" >/dev/null && ok "fastfetch renders logo text unchanged" || bad "fastfetch rendering" "output differs from file"
rm -f "$tmp" "$tmp.raw" "$tmp.out"

if [ -f ~/Downloads/MontanaPalmers.txt ] && [ -f "$DONE/MontanaPalmers.jpg" ]; then
python3 -I - "$DONE/MontanaPalmers.jpg" <<'EOF' && ok "accuracy vs website export (Montana)" || bad "accuracy vs website" "below threshold"
import importlib.machinery, os, re, sys
m = importlib.machinery.SourceFileLoader("lc", os.path.expanduser("~/.local/lib/living-ascii/logo-convert")).load_module()
mine = [re.sub(r"\x1b\[[0-9;]*m", "", l) for l in m.convert(sys.argv[1])]
site = open(os.path.expanduser("~/Downloads/MontanaPalmers.txt"), encoding="ascii").read().split("\n")[:len(mine)]
site = [l.ljust(80)[:80] for l in site] + [" " * 80] * (len(mine) - len(site))
pos = {c: i for i, c in enumerate(m.RAMP)}
pairs = [(a, b) for la, lb in zip(mine, site) for a, b in zip(la.ljust(80), lb)]
exact = sum(a == b for a, b in pairs) / len(pairs)
near = sum(b in pos and abs(pos[a] - pos[b]) <= 2 for a, b in pairs) / len(pairs)
print(f"      exact {exact:.1%}, within 2 ramp steps {near:.1%}")
sys.exit(0 if near >= 0.9 else 1)
EOF
else echo "SKIP  accuracy vs website (needs ~/Downloads/MontanaPalmers.txt and its photo)"; fi

while read -r line; do
  case "$line" in PASS*) ok "${line#PASS  }";; FAIL*) bad "${line#FAIL  }" "see above";; *) echo "      $line";; esac
done < <(python3 -I "$HERE/convert_gone.py" 2>&1)

echo "== phone inbox (logo-inbox), against a stand-in rclone"
while read -r line; do
  case "$line" in PASS*) ok "${line#PASS  }";; FAIL*) bad "${line#FAIL  }" "see above";; *) echo "      $line";; esac
done < <(python3 -I "$HERE/inbox.py" 2>&1)

echo "== settings (liv settings), in a throwaway home"
while read -r line; do
  case "$line" in PASS*) ok "${line#PASS  }";; FAIL*) bad "${line#FAIL  }" "see above";; *) echo "      $line";; esac
done < <(python3 -I "$HERE/settings.py" 2>&1)

echo "== fitting: empty borders and tall photos"
while read -r line; do
  case "$line" in PASS*) ok "${line#PASS  }";; FAIL*) bad "${line#FAIL  }" "see above";; *) echo "      $line";; esac
done < <(python3 -I "$HERE/fitting.py" "$FIX" "$SQUARE" 2>&1)

echo "== wallpapers"
WP=$WALLS
if python3 -c 'import cairo' 2>/dev/null; then
  python3 -I - "$COLOURED_LOGO" "$FIX/wall.png" <<'EOF' && ok "wallpaper: 1920x1080, black background, art centred in the logo's own colours" || bad "wallpaper picture" "see above"
import importlib.machinery, os, re, struct, subprocess, sys
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
m.render(open(sys.argv[1]).read().rstrip("\n").split("\n"), sys.argv[2])
raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", sys.argv[2], "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
w, h = 1920, 1080
assert len(raw) == w * h * 3, f"size {len(raw)}"
px = lambda x, y: tuple(raw[(y * w + x) * 3:(y * w + x) * 3 + 3])
assert all(px(x, y) == (0, 0, 0) for x, y in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (5, h // 2))), "corners not black"
logo = {tuple(int(v) for v in c) for c in re.findall(r"38;2;(\d+);(\d+);(\d+)m", open(sys.argv[1]).read())}
# every lit pixel must be a logo colour, or one fading into black at a smooth glyph edge
def from_logo(c):
    for L in logo:
        k = max(c) / max(L) if max(L) else 0
        if k <= 1.01 and all(abs(c[i] - k * L[i]) <= 3 for i in range(3)):
            return True
    return False
lit = [tuple(raw[i:i + 3]) for i in range(0, len(raw), 3 * 13) if max(raw[i:i + 3]) > 0]
bad = [c for c in lit if not from_logo(c)]
assert lit and not bad, f"{len(bad)} of {len(lit)} pixels use colours that are not in the logo, e.g. {bad[:3]}"
xs = [i // 3 % w for i in range(0, len(raw), 3 * 11) if max(raw[i:i + 3]) > 40]
assert xs and abs((min(xs) + max(xs)) / 2 - w / 2) < w * 0.05, "art not centred"
EOF
  # whole pipeline: a photo dropped in logos-in ends up as an 80-column logo AND a
  # 150-column wallpaper; a new photo with the same name replaces both
  same150(){ python3 -I - "$1" <<'EOF'
import importlib.machinery, os, sys, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
name = sys.argv[1]
logo = os.path.expanduser(f"~/.config/fastfetch/logos/{name}.txt")
ref = tempfile.mktemp(suffix=".png")
m.render(m.art(name, logo), ref)
same = open(ref, "rb").read() == open(os.path.join(m.OUT_DIR, name + ".png"), "rb").read()
os.remove(ref)
sys.exit(0 if same else 1)
EOF
  }
  png="$WALLS/zz-t-pipe.png"
  cp "$SQUARE" "$IN/zz-t-pipe.jpg"
  waitfor "[ -f $DONE/zz-t-pipe.jpg ] && [ -f $png ]" 60; sleep 3
  [ "$(strip "$OUT/zz-t-pipe.txt" | awk '{ print length }' | sort -n | tail -1)" = 80 ] && same150 zz-t-pipe \
    && ok "new photo -> 80-column logo and 150-column wallpaper, automatically" || bad "pipeline 80 -> 150" "wallpaper not drawn from the photo"
  old=$(md5sum < "$png")
  cp "$TALL" "$IN/zz-t-pipe.jpg"
  waitfor "[ -f $DONE/zz-t-pipe-1.jpg ] && [ \"\$(md5sum < $png)\" != '$old' ]" 60; sleep 3
  cmp -s "$TALL" "$DONE/zz-t-pipe.jpg" && cmp -s "$SQUARE" "$DONE/zz-t-pipe-1.jpg" && same150 zz-t-pipe \
    && ok "same name again: the new photo replaces the logo and the wallpaper, old photo kept aside" || bad "replacing a photo" "wallpaper or done/ not updated"
  # the living wallpaper gets the same picture: the photo cropped as the PNG, and its description
  python3 -I - <<'EOF' && ok "living wallpaper data: cropped photo and description, matching the PNG" || bad "living wallpaper data" "see above"
import importlib.machinery, json, os
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
m.load_settings()
d = json.load(open(os.path.join(m.LIVE_DIR, "zz-t-pipe.json")))
assert d["v"] == m.LIVE_VERSION and len(d["pal"]) == 3 and d["cols"] == m.format_of(d["ratio"])[1], d
assert d["format"] == m.format_of(d["ratio"])[0], d
assert len(d["far"]) == 3 and all(len(c) == 6 for c in d["far"]), d["far"]
img = os.path.join(m.LIVE_DIR, "zz-t-pipe.jpg")
assert os.path.exists(img) and d["photo"].endswith("zz-t-pipe.jpg")
lines = m.art("zz-t-pipe", os.path.join(m.LOGO_DIR, "zz-t-pipe.txt"))
assert d["rows"] == len(lines), (d["rows"], len(lines))
assert m.convert.image_size(img) == (d["bw"], d["bh"])
assert d["area"][2] > 0 and d["area"][3] > 0 and d["size"] == list(m.SIZE)
EOF
  rm -f "$OUT/zz-t-pipe.txt" "$DONE"/zz-t-pipe*.jpg
  waitfor "[ ! -e ~/.local/share/fastfetch-ascii-art-terminal-theme/live/zz-t-pipe.json ]" 30 \
    && ok "living wallpaper data removed with its wallpaper" || bad "living wallpaper data" "zz-t-pipe.json left behind"
  cp "$SQUARE" "$DONE/zz-t-wide.jpg"; printf 'x\n' > "$OUT/zz-t-wide.txt"
  python3 -I - "$DONE" <<'EOF' && ok "wallpaper drawn from the photo with the columns of its format; logo without photo uses the logo" || bad "wallpaper columns" "see above"
import importlib.machinery, os, re, sys
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
vis = lambda l: len(re.sub(r"\x1b\[[0-9;]*m", "", l))
used = {}
lines = m.art("zz-t-wide", os.path.expanduser("~/.config/fastfetch/logos/zz-t-wide.txt"), used)
x0, y0, x1, y1 = used["crop"]
assert used["format"] == "square" and max(map(vis, lines)) == used["cols"] == 200, (used, max(map(vis, lines)))
os.remove(os.path.join(sys.argv[1], "zz-t-wide.jpg"))
assert m.art("zz-t-wide", os.path.expanduser("~/.config/fastfetch/logos/zz-t-wide.txt")) == ["x"], "no-photo fallback"
EOF
  rm -f "$OUT/zz-t-wide.txt" "$DONE/zz-t-wide.jpg"
  # spread palette: the 3 colours farthest apart, rare ones ignored
  python3 -I - <<'EOF' && ok "logo-palette --spread: the 3 colours farthest apart, a few stray characters ignored" || bad "spread palette" "see above"
import importlib.machinery, os
m = importlib.machinery.SourceFileLoader("lp", os.path.expanduser("~/.local/lib/living-ascii/logo-palette")).load_module()
cell = lambda r, g, b, n: f"\x1b[38;2;{r};{g};{b}m#" * n
text = cell(200, 40, 40, 500) + cell(170, 30, 30, 400) + cell(40, 60, 210, 120) + cell(40, 200, 60, 80) + cell(250, 250, 0, 1)
got = m.spread(text)
hues = sorted("rgb"[max(range(3), key=lambda i: c[i])] for c in got)
assert hues == ["b", "g", "r"] and got[0][0] > got[0][2], got        # red, blue, green; the yellow speck left out
EOF
  # formats: wide 300, landscape 250, square 200, portrait 150; settings can change them
  python3 -I - <<'EOF' && ok "formats: wide 300, landscape 250, square 200, portrait and taller 150 columns; settings override" || bad "formats" "see above"
import importlib.machinery, os, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
got = [m.format_of(r) for r in (9 / 16, 0.64, 0.66, 3 / 4, 0.89, 0.91, 1.0, 1.11, 1.13, 4 / 3, 2.2)]
assert got == [("wide", 300)] * 2 + [("landscape", 250)] * 3 + [("square", 200)] * 3 + [("portrait", 150)] * 3, got
conf = tempfile.mktemp()
open(conf, "w").write("wallpaper_cols_square = 180\n")
m.CONF = conf; m.load_settings()
assert m.format_of(1.0) == ("square", 180) and m.format_of(0.5) == ("wide", 300)
open(conf, "w").write("wallpaper_cols = 120\n")
m.load_settings()
assert m.format_of(0.5) == ("wide", 120) and m.format_of(2.0) == ("portrait", 120), "one number for all"
os.remove(conf)
EOF
  printf '\e[38;2;200;30;30m$$$$\e[0m\n' > "$OUT/zz-t-wall.txt"
  waitfor "[ -f $WP/zz-t-wall.png ]" 20 && ok "wallpaper drawn automatically for a new logo" || bad "wallpaper sync" "no picture for a new logo"
  rm -f "$OUT/zz-t-wall.txt"
  waitfor "[ ! -e $WP/zz-t-wall.png ]" 20 && ok "wallpaper removed automatically with its logo" || bad "wallpaper sync" "picture left after the logo was removed"
  # the desktop should show exactly: the logos, minus wallpapers dropped on their own,
  # plus wallpapers kept after their logo was dropped (as logo-wallpapers decides)
  python3 -I - <<'EOF' && ok "one wallpaper per logo (plus the kept, minus the dropped)" || bad "wallpaper count" "see above"
import importlib.machinery, os
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
want = {n for n in m.snapshot() if not n.startswith("zz-t-")}
have = {f[:-4] for f in os.listdir(m.OUT_DIR) if f.endswith(".png") and not f.startswith("zz-t-")}
assert want == have, f"missing {sorted(want - have)[:5]}, extra {sorted(have - want)[:5]}"
EOF
  # extended pictures (extend-pictures): which ones, kept after a sync while they fit, cleaned up
  python3 -I - <<'EOF' && ok "extend: only narrow pictures (under half the screen); wide ones and animations left as they are" || bad "extend: which pictures" "see above"
import importlib.machinery, os
m = importlib.machinery.SourceFileLoader("ep", os.path.expanduser("~/.local/lib/living-ascii/extend-pictures")).load_module()
pic = lambda aw, **k: dict({"photo": "file:///x.jpg", "size": [1920, 1080], "area": [0, 84, aw, 912], "cols": 150}, **k)
assert m.side_cols(pic(450)) > 0 and m.side_cols(pic(900)) > 0, "narrow ones"
assert m.side_cols(pic(1000)) == 0 and m.side_cols(pic(1700)) == 0, "wide ones"
assert m.side_cols(pic(450, frames={"grid": [2, 2]})) == 0, "animations"
assert m.side_cols({"area": [0, 0, 450, 900], "size": [1920, 1080]}) == 0, "no photo"
EOF
  python3 -I - <<'EOF' && ok "extend: put back after a sync while it fits; taken out when the picture changed or its file is gone" || bad "extend: after a sync" "see above"
import importlib.machinery, json, os, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
d = tempfile.mkdtemp(); m.LIVE_DIR = d
jpg = os.path.join(d, "zz-t-e.ext.jpg"); open(jpg, "wb").write(b"x")
ext = {"photo": "file://" + jpg, "bw": 2000, "bh": 900, "grow": 3.0, "area": [0, 84, 1350, 912], "cols": 450}
pic = {"name": "zz-t-e", "bw": 640, "bh": 900, "area": [735, 84, 450, 912]}
put = lambda f, v: json.dump(v, open(os.path.join(d, f), "w"))
get = lambda: json.load(open(os.path.join(d, "zz-t-e.json")))
put("zz-t-e.json", pic); put("zz-t-e.ext.json", {"v": 1, "key": {"bw": 640, "bh": 900, "area": [735, 84, 450, 912]}, "ext": ext})
m.add_extensions(); assert get().get("ext") == ext, "not put back"
put("zz-t-e.json", dict(pic, area=[700, 84, 520, 912])); m.add_extensions()
assert "ext" not in get(), "kept for a picture that changed"
put("zz-t-e.json", dict(pic, ext=ext)); os.remove(jpg); m.add_extensions()
assert "ext" not in get(), "kept without its photo"
EOF
  python3 -I - <<'EOF' && ok "extend: the background work follows your own setting: not a test sample's, never while stopped" || bad "extend: when it runs" "see above"
import importlib.machinery, json, os, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
d = tempfile.mkdtemp(); m.HOME = d; m.WALL_STATE = os.path.join(d, "state.json")
os.makedirs(os.path.join(d, ".config"))
conf = lambda on: open(os.path.join(d, ".config", "plasma-org.kde.plasma.desktop-appletsrc"), "w").write(f"[x]\nExtend={'true' if on else 'false'}\n")
state = lambda st: json.dump(st, open(m.WALL_STATE, "w"))
conf(True); state({}); assert m.extend_wanted(), "your setting on"
conf(False); assert not m.extend_wanted(), "your setting off"
conf(True); state({"test": {"fx": {"Extend": False}}}); assert not m.extend_wanted(), "a sample turned it on"
conf(False); state({"test": {"fx": {"Extend": True}}}); assert m.extend_wanted(), "a sample turned it off"
conf(True); state({"stopped": {"on": True}}); assert not m.extend_wanted(), "while stopped"
open(os.path.join(d, ".config", "plasma-org.kde.plasma.desktop-appletsrc"), "w").write("[x]\nPuddle=true\n"); state({})
assert m.setting_wanted("Puddle") and not m.extend_wanted(), "the puddle: its own setting"
open(os.path.join(d, ".config", "plasma-org.kde.plasma.desktop-appletsrc"), "w").write("[x]\nUnfold=true\n")
assert m.extend_wanted(), "unfold shows the extensions: they are made for it too"
state({"stopped": {"on": True}}); assert not m.setting_wanted("Puddle"), "the puddle: never while stopped"
EOF
  python3 -I - <<'EOF' && ok "extend: the cleanup keeps the extension of a picture, removes that of a picture gone" || bad "extend: cleanup" "see above"
import importlib.machinery, os, re
src = open(os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).read()
# the cleanup's own rule, run on names
body = re.search(r"\n            stem = f\n(.*?)\n            if f\.endswith\(\(", src, re.S).group(1)
def stem(f):
    loc = {"f": f}
    exec("stem = f\n" + "\n".join(l[12:] for l in body.splitlines()), {}, loc)
    return loc["stem"]
for f, s in (("A.json", "A"), ("A.jpg", "A"), ("A.ext.jpg", "A"), ("A.ext.json", "A"), ("A.edge.png", "A"), ("A.frames.jpg", "A"), ("A.b.jpg", "A.b"),
             ("A.puddle.jpg", "A"), ("A.puddle.edge.png", "A"), ("A.puddle.json", "A"),
             ("A.ext.puddle.jpg", "A"), ("A.ext.puddle.edge.png", "A"), ("A.ext.puddle.json", "A")):
    assert stem(f) == s, (f, stem(f))
EOF
  # puddles (setting Puddle): made by logo-wallpapers itself, with nothing to install
  python3 -I - "$TALL" <<'EOF' && ok "puddle: around a picture: the picture itself untouched and in the same place on screen, fading to black" || bad "puddle: a real picture" "see above"
import importlib.machinery, os, subprocess, sys, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
d = tempfile.mkdtemp()
data = {"name": "zz-t-pud", "photo": "file://" + sys.argv[1], "bw": 720, "bh": 890, "size": [1920, 1080],
        "area": [740, 84, 440, 912], "cols": 150, "rows": 90}
p = m.puddle_make("zz-t-pud", data, d)
ox, oy = (p["bw"] - 720) // 2, (p["bh"] - 890) // 2
assert ox > 0 and oy > 0 and p["bw"] == 720 + 2 * ox and p["bh"] == 890 + 2 * oy, p
sx, sy = p["area"][2] / p["bw"], p["area"][3] / p["bh"]
assert abs(sx - 440 / 720) < 1e-6 and abs(sy - 912 / 890) < 1e-6, "stretched differently"
assert abs(p["area"][0] + ox * sx - 740) < 0.01 and abs(p["area"][1] + oy * sy - 84) < 0.01, "the picture moved"
assert p["cols"] == round(150 * p["grow"]) and abs(p["grow"] - p["area"][2] / 440) < 1e-9, "columns"
assert p["area"][1] >= -0.01 and p["area"][1] + p["area"][3] <= 1080.01, "beyond the screen"
big = os.path.join(d, "zz-t-pud.puddle.jpg")
assert os.path.exists(os.path.join(d, "zz-t-pud.puddle.edge.png")), "no edge map"
mid = m.raw_rgb(["-i", big, "-vf", f"crop=720:890:{ox}:{oy}"], 720 * 890 * 3)
src = m.raw_rgb(["-i", sys.argv[1]], 720 * 890 * 3)
assert sum(abs(a - b) for a, b in zip(mid[::97], src[::97])) / len(mid[::97]) < 4, "the picture changed"
w, h = p["bw"], p["bh"]
out = m.raw_rgb(["-i", big], w * h * 3)
col = lambda x: [out[(y * w + x) * 3 + k] for y in range(0, h, 7) for k in range(3)]
mean = lambda v: sum(v) / len(v)
assert mean(col(0)) < 8 and mean(col(w - 1)) < 8, "the ends are not black"
assert mean(col(ox - 3)) > 20, "nothing next to the picture"
again = m.puddle_make("zz-t-pud", data, tempfile.mkdtemp())
assert again == {**p, "photo": again["photo"], "edge": again["edge"]}, "not the same each time"
full = dict(data, area=[0, 0, 1920, 1080], cols=300, rows=150)
assert m.puddle_make("zz-t-pud", full, d) is None, "no room, yet a puddle"
# a dark border: no puddle (it would draw a ring), only a short dissolve into the black,
# never brighter than the border; and its dark-edges map as low as the frame's own (with
# dark edges, a flat dark frame and its dissolve melt away together)
dark = os.path.join(d, "dark.jpg")
subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=c=0x1c1c1c:s=720x890", "-frames:v", "1", dark], check=True)
q = m.puddle_make("zz-t-dark", dict(data, photo="file://" + dark), d)
out = m.raw_rgb(["-i", os.path.join(d, "zz-t-dark.puddle.jpg")], q["bw"] * q["bh"] * 3)
w = q["bw"]; ox = (w - 720) // 2; oy = (q["bh"] - 890) // 2
nearby = [out[(y * w + x) * 3] for y in range(oy + 50, oy + 840, 5) for x in range(ox - 20, ox - 2)]
far = [out[(y * w + x) * 3] for y in range(0, q["bh"], 5) for x in range(0, max(1, ox - 110))]
assert max(nearby) <= 0x1c + 6 and sum(nearby) / len(nearby) > 8, ("not a dissolve of the border", max(nearby), sum(nearby) / len(nearby))
assert max(far) < 8, ("a puddle around a dark border", max(far))
ep = os.path.join(d, "zz-t-dark.puddle.edge.png")              # (a point per character)
gw, gh = m.convert.image_size(ep); gx, gy = (gw - 150) // 2, (gh - 90) // 2
em = m.raw_rgb(["-i", ep], gw * gh * 3)
mapped = [em[(y * gw + x) * 3] for y in range(gy + 5, gy + 85) for x in range(max(0, gx - 4), gx)]
assert max(mapped) <= 0x1c + 6, ("its dark-edges map higher than the frame's: a ring with dark edges", max(mapped))
EOF
  python3 -I - <<'EOF' && ok "edge-lines: a thin dark line at an edge found and taken away; clean pictures, frames, half lines and dark pictures left alone" || bad "edge-lines" "see above"
import importlib.machinery, os
el = importlib.machinery.SourceFileLoader("el", os.path.expanduser("~/.local/lib/living-ascii/edge-lines")).load_module()
W, H = 60, 40
def pic(f):                       # f(x, y) -> grey level
    return bytes(v for y in range(H) for x in range(W) for v in (f(x, y),) * 3)
at = lambda rgb, x, y: rgb[(y * W + x) * 3]
clean = pic(lambda x, y: 100 + (x * 7 + y * 3) % 40)
assert el.clean(clean, W, H) is clean and not any(el.find(clean, W, H).values()), "a clean picture changed"
right = pic(lambda x, y: 10 if x == W - 1 else 120)
assert el.find(right, W, H) == {"left": 0, "right": 1, "top": 0, "bottom": 0}, el.find(right, W, H)
out = el.clean(right, W, H)
assert all(at(out, W - 1, y) == 120 for y in range(H)) and all(at(out, x, y) == at(right, x, y) for x in range(W - 1) for y in range(H)), "more than the line"
top = pic(lambda x, y: 15 if y < 2 else 130)
assert el.find(top, W, H)["top"] == 2 and all(at(el.clean(top, W, H), x, 0) == 130 for x in range(W)), "top"
frame = pic(lambda x, y: 10 if x < 6 else 120)
assert not any(el.find(frame, W, H).values()), "a frame (a wide dark band) taken for a line"
half = pic(lambda x, y: 10 if x == 0 and y < H // 2 else 120)
assert not any(el.find(half, W, H).values()), "a line along half the side only"
dark = pic(lambda x, y: 4 if x == 0 else 15)
assert not any(el.find(dark, W, H).values()), "a dark picture"
EOF
  python3 -I - <<'EOF' && ok "puddle: a photo with a crop line at its edge: no dark line between it and its puddle" || bad "puddle: a crop line" "see above"
import importlib.machinery, os, subprocess, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
d = tempfile.mkdtemp(); ph = os.path.join(d, "lined.png")
subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=c=0xc09030:s=720x890", "-vf",
                "drawbox=x=718:y=0:w=2:h=890:color=0x101010:t=fill", "-frames:v", "1", ph], check=True)
data = {"name": "zz-t-line", "photo": "file://" + ph, "bw": 720, "bh": 890, "size": [1920, 1080],
        "area": [740, 84, 440, 912], "cols": 150, "rows": 90}
p = m.puddle_make("zz-t-line", data, d)
w, h = p["bw"], p["bh"]; ox, oy = (w - 720) // 2, (h - 890) // 2
out = m.raw_rgb(["-i", os.path.join(d, "zz-t-line.puddle.jpg")], w * h * 3)
lum = lambda x, y: sum(out[(y * w + x) * 3 + k] for k in range(3)) / 3
row = [sum(lum(x, y) for y in range(oy + 100, oy + 790, 5)) / 138 for x in range(ox + 712, ox + 728)]
assert min(row) > 0.85 * row[0], ("a dark line at the picture's right edge", [round(v) for v in row])
assert not os.path.exists(os.path.join(d, "zz-t-line.clean.jpg")), "its cleaned copy left behind"
EOF
  python3 -I - <<'EOF' && ok "puddle: no seam: next to the picture it is its edge itself, then fades (no darker line there)" || bad "puddle: a seam" "see above"
import importlib.machinery, os, subprocess, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
d = tempfile.mkdtemp(); flat = os.path.join(d, "flat.jpg")
subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=c=0xc09030:s=720x890", "-frames:v", "1", flat], check=True)
data = {"name": "zz-t-seam", "photo": "file://" + flat, "bw": 720, "bh": 890, "size": [1920, 1080],
        "area": [740, 84, 440, 912], "cols": 150, "rows": 90}
p = m.puddle_make("zz-t-seam", data, d)
w, h = p["bw"], p["bh"]; ox, oy = (w - 720) // 2, (h - 890) // 2
out = m.raw_rgb(["-i", os.path.join(d, "zz-t-seam.puddle.jpg")], w * h * 3)
lum = lambda x, y: sum(out[(y * w + x) * 3 + k] for k in range(3)) / 3
edge = sum(lum(ox, y) for y in range(oy + 100, oy + 790, 5)) / 138
col = [sum(lum(ox - i, y) for y in range(oy + 100, oy + 790, 5)) / 138 for i in range(1, 12)]
assert col[0] > 0.9 * edge, ("darker right next to the picture", edge, col)
assert all(col[i + 1] <= col[i] + 3 for i in range(len(col) - 1)), ("a darker line, then lighter", col)
EOF
  python3 -I - <<'EOF' && ok "puddle of an extension: as wide as it, fading out as its sides do (not a band over the picture alone)" || bad "puddle: an extension" "see above"
import importlib.machinery, os, subprocess, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
d = tempfile.mkdtemp(); ext = os.path.join(d, "ext.jpg")
# an extension as extend-pictures makes it: the picture in the middle half, the sides fading to black
core = 0.5
fade = "pow(max(0,1-max(0,abs((X+0.5)/W-0.5)-0.25)/0.25),1.6)"
subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=c=0x785028:s=1440x890", "-vf",
                f"geq=r='r(X,Y)*{fade}':g='g(X,Y)*{fade}':b='b(X,Y)*{fade}'", "-frames:v", "1", ext], check=True)
data = {"name": "zz-t-ext", "photo": "file://" + ext, "bw": 1440, "bh": 890, "size": [1920, 1080],
        "area": [300, 84, 1320, 912], "cols": 300, "rows": 90}
def band(c):
    p = m.puddle_make("zz-t-ext", data, tempfile.mkdtemp() if c is None else d, core=c)
    w, h = p["bw"], p["bh"]; oy = (h - 890) // 2
    out = m.raw_rgb(["-i", os.path.join(d if c else os.path.dirname(urllib_path(p["photo"])), "zz-t-ext.puddle.jpg")], w * h * 3)
    ox = (w - 1440) // 2
    # just above the picture: how bright, across the extension (in tenths of it)
    row = lambda x: sum(out[((oy - y) * w + ox + x) * 3] for y in range(2, 6)) / 4
    return [round(sum(row(x) for x in range(i * 144, (i + 1) * 144, 6)) / 24) for i in range(10)]
import urllib.parse
urllib_path = lambda u: urllib.parse.unquote(u[len("file://"):])
old, new = band(None), band(core)
assert new[0] < 6 and new[-1] < 6, ("not out at the ends", new)
assert new[4] > 25 and new[5] > 25, ("nothing over the picture", new)
# (the picture: the middle half, tenths 2.5 to 7.5; the sides fade over the rest)
assert new[1] > 25 and new[8] > 25, ("a band over the picture alone", old, new)
assert new[0] < new[1] < new[2] and new[9] < new[8] < new[7], ("not fading as the sides", new)
EOF
  python3 -I - <<'EOF' && ok "puddle: put back after a sync while it fits; taken out when the picture changed, made again; only photos; the extension's own" || bad "puddle: after a sync" "see above"
import importlib.machinery, json, os, tempfile
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
d = tempfile.mkdtemp(); m.LIVE_DIR = d
pic = {"name": "zz-t-p", "photo": "file://" + d + "/zz-t-p.jpg", "bw": 640, "bh": 900, "size": [1920, 1080],
       "area": [735, 84, 450, 912], "cols": 150, "rows": 90}
put = lambda f, v: json.dump(v, open(os.path.join(d, f), "w"))
get = lambda: json.load(open(os.path.join(d, "zz-t-p.json")))
jpg = os.path.join(d, "zz-t-p.puddle.jpg"); open(jpg, "wb").write(b"x")
pud = {"photo": "file://" + jpg, "bw": 700, "bh": 950, "area": [700, 60, 520, 960], "cols": 173, "rows": 95, "grow": 1.15}
put("zz-t-p.json", pic); put("zz-t-p.puddle.json", {"v": m.PUDDLE_V, "key": m.puddle_key(pic), "puddle": pud})
assert m.live_pictures() == ["zz-t-p.json"], m.live_pictures()
m.add_puddles(); assert get()["puddle"] == pud, "not put back"
put("zz-t-p.json", dict(pic, cols=160)); m.add_puddles(); assert "puddle" not in get(), "kept for a changed picture"
assert m.puddle_done("zz-t-p", dict(pic, cols=160)) is None, "not made again"
put("zz-t-p.json", pic); m.add_puddles(); assert get()["puddle"] == pud
os.remove(jpg); m.add_puddles(); assert "puddle" not in get(), "kept with its file gone"
put("zz-t-p.puddle.json", {"v": m.PUDDLE_V - 1, "key": m.puddle_key(pic), "puddle": pud})
assert m.puddle_done("zz-t-p", pic) is None, "an older puddle kept"
assert m.puddle_wants(pic) and not m.puddle_wants(dict(pic, still=pic["photo"], frames={"grid": [2, 2]})), "animations"
assert not m.puddle_wants({k: v for k, v in pic.items() if k != "photo"}), "no photo"
# an extended picture: its extension's own puddle, its growth counted from the picture itself
ext = {"photo": "file://" + d + "/zz-t-p.ext.jpg", "bw": 1500, "bh": 900, "cols": 330, "area": [440, 84, 1050, 912], "grow": 2.2}
put("zz-t-p.json", dict(pic, ext=ext)); put("zz-t-p.puddle.json", {"v": m.PUDDLE_V, "key": m.puddle_key(pic), "puddle": None})
view = m.ext_view(get())
assert view["area"] == ext["area"] and view["cols"] == 330 and view["rows"] == 90 and "edge" not in view and "ext" not in view, view
ejpg = os.path.join(d, "zz-t-p.ext.puddle.jpg"); open(ejpg, "wb").write(b"x")
epud = {"photo": "file://" + ejpg, "bw": 1600, "bh": 1000, "area": [400, 40, 1130, 1000], "cols": 355, "rows": 99, "grow": 1.1}
put("zz-t-p.ext.puddle.json", {"v": m.PUDDLE_V, "key": m.puddle_key(view), "puddle": epud})
assert m.puddle_done("zz-t-p.ext", view) is None, "an extension's puddle made the old way kept"
put("zz-t-p.ext.puddle.json", {"v": m.PUDDLE_V, "xv": m.PUDDLE_EXT_V, "key": m.puddle_key(view), "puddle": epud})
assert m.live_pictures() == ["zz-t-p.json"], m.live_pictures()
m.add_puddles(); got = get().get("extpuddle")
assert got and abs(got["grow"] - 2.2 * 1.1) < 1e-9 and got["area"] == epud["area"], got
put("zz-t-p.json", pic); m.add_puddles(); assert "extpuddle" not in get(), "an extension's puddle with no extension"
EOF
  # liv extend off NAME: never extended (its extension and puddle deleted, never put back); on: again
  NX=$(mktemp -d); mkdir -p "$NX/live" "$NX/state/logo-wall"
  python3 -I - "$NX" <<'EOF' && ok "extend off: a picture never extended (files gone, not put back by a sync, listed); on: again" || bad "extend off" "see above"
import importlib.machinery, json, os, subprocess, sys
d = sys.argv[1]; L = d + "/live"
key = {"bw": 640, "bh": 900, "area": [735.0, 84.0, 450.0, 912.0]}
ext = {"photo": "file://" + L + "/zz-t-n.ext.jpg", "grow": 2.2}
json.dump({"name": "zz-t-n", "bw": 640, "bh": 900, "area": [735, 84, 450, 912], "ext": ext, "extpuddle": {"grow": 2.5}}, open(L + "/zz-t-n.json", "w"))
for e in (".ext.jpg", ".ext.puddle.jpg", ".ext.puddle.edge.png", ".ext.puddle.json"): open(L + "/zz-t-n" + e, "wb").write(b"x")
json.dump({"v": 1, "key": key, "ext": ext}, open(L + "/zz-t-n.ext.json", "w"))
env = dict(os.environ, LIV_LIVE_DIR=L, XDG_STATE_HOME=d + "/state", LIV_NO_RESHOW="1")
ep = os.path.expanduser("~/.local/lib/living-ascii/extend-pictures")
subprocess.run([ep, "off", "zz-t-n"], env=env, check=True, capture_output=True)
assert sorted(os.listdir(L)) == ["zz-t-n.json"], os.listdir(L)
got = json.load(open(L + "/zz-t-n.json")); assert "ext" not in got and "extpuddle" not in got, got
assert "off   zz-t-n" in subprocess.run([ep, "--list"], env=env, capture_output=True, text=True).stdout
m = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
m.LIVE_DIR = L; m.WALL_STATE = d + "/state/logo-wall/state.json"
open(L + "/zz-t-n.ext.jpg", "wb").write(b"x"); json.dump({"v": 1, "key": key, "ext": ext}, open(L + "/zz-t-n.ext.json", "w"))
m.add_extensions(); assert "ext" not in json.load(open(L + "/zz-t-n.json")), "put back while off"
subprocess.run([ep, "on", "zz-t-n"], env=env, check=True, capture_output=True)
m.add_extensions(); assert json.load(open(L + "/zz-t-n.json")).get("ext") == ext, "not put back once on"
EOF
  rm -rf "$NX"
  if [ -x ~/.local/share/living-ascii/rembg-venv/bin/python ]; then
    ~/.local/share/living-ascii/rembg-venv/bin/python -I - <<'EOF' && ok "extend: a thin dark line at the photo's edge (a crop's leftover) is not extended: the side starts as the picture" || bad "extend: an edge line" "see above"
import importlib.machinery, os, numpy as np
m = importlib.machinery.SourceFileLoader("ep", os.path.expanduser("~/.local/lib/living-ascii/extend-pictures")).load_module()
P = np.full((50, 40, 3), 120, np.uint8)
line = P.copy(); line[:, -1] = 10; line[:, -2] = 60                    # a 2-pixel dark line on the right
Q = m.Extender.without_edge_lines(line)
assert (Q[:, -2:] == 120).all() and (Q[:, :-2] == line[:, :-2]).all(), "not taken away, or more changed"
assert (m.Extender.without_edge_lines(P) == P).all(), "a picture without one changed"
frame = P.copy(); frame[:, -6:] = 10                                    # a wide dark border: a frame, kept
assert (m.Extender.without_edge_lines(frame) == frame).all(), "a frame taken for a line"
left = P.copy(); left[:, 0] = 5
assert (m.Extender.without_edge_lines(left)[:, 0] == 120).all(), "the left edge"
EOF
    # the seam between the picture and a side: a dark line there filled in, the rest left
    NX=$(mktemp -d)
    ~/.local/share/living-ascii/rembg-venv/bin/python -I - "$NX" <<'EOF' && ok "extend: a dark line down a seam (the picture's border, or the side's start) is filled in; steps and the rest kept" || bad "extend: a seam line" "see above"
import importlib.machinery, os, sys, json, numpy as np
from PIL import Image
m = importlib.machinery.SourceFileLoader("ep", os.path.expanduser("~/.local/lib/living-ascii/extend-pictures")).load_module()
rnd = np.random.default_rng(3)
T = np.clip(rnd.normal(150, 15, (80, 200, 3)), 0, 255).astype(np.uint8)          # a texture
for wd in (2, 7):                                                            # a hairline, a band
    a = T.copy(); a[:, 100:100 + wd] = 20
    o = m.mend_seams(a, (100,))
    seam = o[:, 100:100 + wd].astype(float).mean()
    assert seam > 120, f"{wd} px line left: {seam:.0f}"
    assert (o[:, :88] == a[:, :88]).all() and (o[:, 100 + wd + 12:] == a[:, 100 + wd + 12:]).all(), "changed away from the seam"
step = T.copy(); step[:, 100:] = 15                                          # dark beside bright: no line
assert (m.mend_seams(step, (100,)) == step).all(), "a step changed"
assert (m.mend_seams(T, (100,)) == T).all(), "a seam without a line changed"
far = T.copy(); far[:, 140:142] = 20                                         # a line away from the seam: art
assert (m.mend_seams(far, (100,)) == far).all(), "a line away from the seam changed"
# extensions made before: mended once in place, their halo made again (removed)
L = sys.argv[1]; os.environ["LIV_LIVE_DIR"] = L
m = importlib.machinery.SourceFileLoader("ep2", os.path.expanduser("~/.local/lib/living-ascii/extend-pictures")).load_module()
Image.fromarray(T[:, 50:150]).save(L + "/zz-s.jpg")
a = T.copy(); a[:, 50:52] = 20; Image.fromarray(a).save(L + "/zz-s.ext.jpg", quality=95)
json.dump({"name": "zz-s", "photo": "file://" + L + "/zz-s.jpg"}, open(L + "/zz-s.json", "w"))
json.dump({"v": m.EXT_V, "key": {}, "ext": {"photo": "file://" + L + "/zz-s.ext.jpg"}}, open(L + "/zz-s.ext.json", "w"))
open(L + "/zz-s.ext.puddle.json", "w").write("{}")
assert m.mend_old() == 1, "not mended"
got = np.asarray(Image.open(L + "/zz-s.ext.jpg").convert("RGB"), float)
assert got[:, 50:52].mean() > 120, "the line still there"
assert json.load(open(L + "/zz-s.ext.json")).get("mend") == m.MEND_V, "not marked"
assert not os.path.exists(L + "/zz-s.ext.puddle.json"), "its halo kept"
assert m.mend_old() == 0, "mended twice"
EOF
    rm -rf "$NX"
    # the same line where a picture meets its puddle (edge-lines mend, plain Python), all four sides
    NX=$(mktemp -d)
    python3 -I - "$NX" <<'EOF' && ok "puddle: a dark line where the picture meets its puddle is filled in, on every side; the rest kept" || bad "puddle: a border line" "see above"
import importlib.machinery, os, sys, json, random
el = importlib.machinery.SourceFileLoader("el", os.path.expanduser("~/.local/lib/living-ascii/edge-lines")).load_module()
r = random.Random(3); w, h = 220, 200
base = bytes(max(0, min(255, int(r.gauss(150, 15)))) for _ in range(w * h * 3))
box = (60, 50, 160, 150)                       # the picture, inside its puddle
lum = lambda b, x, y: sum(b[(y * w + x) * 3:(y * w + x) * 3 + 3]) / 3
def with_line(xs=(), ys=()):
    a = bytearray(base)
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            if x in xs or y in ys:
                a[(y * w + x) * 3:(y * w + x) * 3 + 3] = b"\x14\x14\x14"
    return bytes(a)
for xs, ys, where in (((158, 159), (), "right"), ((60,), (), "left"), ((), (50, 51), "top"), ((), (148, 149), "bottom")):
    a = with_line(xs, ys); o = el.mend(a, w, h, box)
    pts = [(x, 100) for x in xs] + [(110, y) for y in ys]
    assert all(lum(o, x, y) > 110 for x, y in pts), (where, [lum(o, x, y) for x, y in pts])
    near = lambda x, y: (any(abs(x - c) <= 12 for c in xs) and box[1] <= y < box[3]) or (any(abs(y - c) <= 12 for c in ys) and box[0] <= x < box[2])
    assert all(o[(y * w + x) * 3] == a[(y * w + x) * 3] for y in range(h) for x in range(w) if not near(x, y)), where + ": more changed"
assert el.mend(base, w, h, box) is base, "a puddle without a line changed"
# puddles made before: mended once in place (logo-wallpapers' mend_puddles), marked
L = sys.argv[1]; os.environ["LIV_LIVE_DIR"] = L
lw = importlib.machinery.SourceFileLoader("lw", os.path.expanduser("~/.local/lib/living-ascii/logo-wallpapers")).load_module()
lw.LIVE_DIR = L
el.write(L + "/zz-p.puddle.jpg", with_line((158, 159)), w, h)
json.dump({"v": lw.PUDDLE_V, "key": {"bw": 100, "bh": 100}, "puddle": {"photo": "file://" + L + "/zz-p.puddle.jpg", "bw": w, "bh": h}},
          open(L + "/zz-p.puddle.json", "w"))
assert lw.mend_puddles() == 1, "not mended"
got, _, _ = el.read(L + "/zz-p.puddle.jpg")
assert lum(got, 158, 100) > 110, "the line still there"
assert json.load(open(L + "/zz-p.puddle.json")).get("mend") == lw.PUDDLE_MEND, "not marked"
assert lw.mend_puddles() == 0, "mended twice"
EOF
    rm -rf "$NX"
  fi
  if [ -x ~/.local/share/living-ascii/rembg-venv/bin/python ] && [ -f ~/.local/share/living-ascii/models/lama_fp32.onnx ]; then
    ELIVE=$(mktemp -d)
    python3 -I - "$TALL" "$ELIVE" <<'EOF'
import json, os, sys
json.dump({"name": "zz-t-ext", "photo": "file://" + sys.argv[1], "bw": 720, "bh": 890, "size": [1920, 1080],
           "area": [740, 84, 440, 912], "cols": 150, "rows": 90}, open(os.path.join(sys.argv[2], "zz-t-ext.json"), "w"))
EOF
    LIV_LIVE_DIR="$ELIVE" extend-pictures zz-t-ext >/dev/null 2>&1
    ~/.local/share/living-ascii/rembg-venv/bin/python -I - "$TALL" "$ELIVE" <<'EOF' && ok "extend: a real picture extended: wider, the photo untouched in the middle, fading to black at the ends" || bad "extend: a real picture" "see above"
import json, os, sys
import numpy as np
from PIL import Image
d = json.load(open(os.path.join(sys.argv[2], "zz-t-ext.json")))
e = d["ext"]
big = np.asarray(Image.open(os.path.join(sys.argv[2], "zz-t-ext.ext.jpg")).convert("RGB"), np.float32)
src = np.asarray(Image.open(sys.argv[1]).convert("RGB"), np.float32)
assert big.shape[0] == src.shape[0] and big.shape[1] == e["bw"] and e["grow"] > 1.5, (big.shape, e)
x0 = (big.shape[1] - src.shape[1]) // 2
assert np.abs(big[:, x0:x0 + src.shape[1]] - src).mean() < 4, "the photo changed"
assert big[:, :3].mean() < 6 and big[:, -3:].mean() < 6, "the ends are not black"
assert big[:, x0 - 20:x0].mean() > 10, "nothing next to the picture"
cx = e["area"][0] + e["area"][2] / 2
assert abs(cx - (740 + 220)) < 2 and abs(e["area"][2] - 440 * e["grow"]) < 2, "not centred on the picture"
assert e["cols"] == round(150 * e["grow"]), "columns"
EOF
    rm -rf "$ELIVE"
  else
    echo "SKIP  extend: a real picture (not set up: liv extend setup)"
  fi
else
  echo "SKIP  wallpapers (pycairo not installed)"
fi

echo "== desktop slideshow (wall), without touching the desktop"
while read -r line; do
  case "$line" in
    PASS*) ok "${line#PASS  }";;
    FAIL*) bad "${line#FAIL  }" "see above";;
    "EXIT  0"|"EXIT  1") ;;                        # 1: some failed (reported above)
    EXIT*) bad "wall tests" "the test script stopped (${line}): see the error above";;
    *) echo "      $line";;
  esac
done < <(python3 -I "$HERE/wall.py" 2>&1; echo "EXIT  $?")
systemctl --user is-active --quiet wall.timer && ok "wall.timer active" || bad "wall.timer" "not active"

echo "== liv (one command), against stand-ins that only say what they would run"
L=$(mktemp -d)
cp "$HERE/../bin/liv" "$L/liv"
for p in wall art-drop logo-undo logo-restore logo-compare logo-palette logo-inbox settings; do
  printf '#!/bin/sh\n[ "%s $*" = "wall name" ] && { echo Cur; exit 0; }\necho "%s $*"\n' "$p" "$p" > "$L/$p"; chmod +x "$L/$p"
done
got=$(cd "$L" && for c in "" "n" "p" "r" "mix on" "mix calm off" "hw" "sw" "status" "show Gho" "show" "list" "browse" \
  "slideshow pause" "slideshow every 10m" "slideshow order random" "live on" "set speed 2" "config" "config on Calm" "config off" \
  "config random all" "config keep" "test next" "remove" "remove X --desktop" "remove --terminal" "undo" "restore X" "logo palette X" \
  "logo compare X" "inbox" "inbox status" "inbox setup gdrive:x" "settings set font F" "sidebar go"; do ./liv $c 2>&1; done | tr '\n' '|')
want="wall panel|wall next|wall prev|wall random now|wall random on|wall random calm off|wall windows hide|wall windows show|wall status|wall set Gho|wall shell|wall list|wall browse|wall pause|wall every 10m|wall order random|wall live on|wall fx speed 2|wall preset list|wall preset check Calm|wall preset uncheck|wall preset random all|wall preset keep|wall test next|art-drop both Cur|art-drop desk X|art-drop shell|logo-undo |logo-restore X|logo-palette X|logo-compare X|logo-inbox name|logo-inbox status|logo-inbox setup gdrive:x|settings set font F|wall panel go|"
[ "$got" = "$want" ] && ok "liv: every command (and n p r hw sw) runs the right program" || bad "liv commands" "got: $got"
"$L/liv" nope >/dev/null 2>&1 && bad "liv" "an unknown command is accepted" || ok "liv: an unknown command is refused"
missing=$(for w in $("$L/liv" help | awk '/^  liv /{split(substr($0, 3, 21), u, " "); if (u[2] != "") print u[2]}' | sort -u); do "$L/liv" help "$w" >/dev/null 2>&1 || echo "$w"; done)
[ -z "$missing" ] && ok "liv help: every command in the list has its help" || bad "liv help" "no help for: $missing"
if command -v fish >/dev/null; then
  got=$(PATH="$L:$PATH" fish --no-config -c '
    for f in __liv_logo_next __liv_logo_prev __liv_logo_name __liv_logo_browse
      function $f --inherit-variable f; echo $f $argv; end
    end
    source '"$HERE"'/../fish/functions/liv.fish
    liv logo next; liv logo prev; liv logo name; liv browse --logos --last 5; liv n' 2>&1 | tr '\n' '|')
  [ "$got" = "__liv_logo_next|__liv_logo_prev|__liv_logo_name|__liv_logo_browse --last 5|wall next|" ] \
    && ok "liv (fish): the terminal logo in this shell, the rest to the liv program" || bad "liv fish" "got: $got"
  fish -n "$HERE/../fish/completions/liv.fish" && ok "liv: completions parse" || bad "liv completions" "fish -n failed"
fi
rm -rf "$L"

echo "== sidebar (wall panel), against a stand-in wall that only records"
if command -v qml6 >/dev/null && [ -n "${WAYLAND_DISPLAY:-}" ]; then
  T=$(mktemp -d)
  # json as the real one, but never in test mode (you may be in the middle of one)
  printf '#!/bin/sh\necho "$*" >> %s/log\ncase "$1" in\n  json) "%s" json | python3 -c "import json,sys; d=json.load(sys.stdin); d[\\"test\\"]={\\"on\\": False, \\"count\\": 0, \\"folder\\": \\"/x\\"}; d[\\"live\\"]=d[\\"on\\"]=True; d[\\"next_at\\"]=__import__(\\"time\\").time()+100; d[\\"random\\"]=False; d[\\"turns\\"]=False; d[\\"turn_all\\"]=True; d[\\"banned\\"]=[]; d[\\"presets\\"]=[{\\"name\\": \\"T\\", \\"on\\": False, \\"turn\\": False, \\"text\\": \\"fade\\"}]; d[\\"preset_random\\"]=None; d[\\"preset_on\\"]=None; print(json.dumps(d))" ;;\n  preview|commands) exec "%s" "$@" ;;\n  *) echo "ok: $*" ;;\nesac\n' "$T" "$HOME/.local/lib/living-ascii/wall" "$HOME/.local/lib/living-ascii/wall" > "$T/wall"
  chmod +x "$T/wall"
  # (living mode, slideshow on) open look: each picture -> random mix; saved: the list, T takes
  # turns (space), on now (Enter), back (esc); open effects, next transition, colour version on;
  # find a picture by name, Enter; n does nothing
  timeout 60 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall" --test "--keys=\\njlj\\n \\n\\ejjj\\njjljl/AdamC\\nn" --shot="$T/shot.png" >/dev/null 2>&1
  got=$(grep -v '^json\|^preview\|^commands\|^panel cursor' "$T/log" 2>/dev/null | tr '\n' '|')
  case "$got" in
    "random on|preset in T|preset use T|fx transition "*"|fx transition-colour "*"|set "*"|") ok "sidebar: look: each picture, the saved list (in turn, on now); effects; a picture by name; n does nothing ($got)";;
    *) bad "sidebar keys" "recorded: ${got:-nothing}";;
  esac
  # the mix's bans: the list, typed to find one, space bans it
  : > "$T/log"
  sed 's/d\[\\"random\\"\]=False;/d[\\"random\\"]=True;/' "$T/wall" > "$T/wall3"; chmod +x "$T/wall3"
  timeout 40 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall3" --test "--keys=\\njjjjj\\ndrift \\e" --shot="$T/bans.png" >/dev/null 2>&1
  got=$(grep -v '^json\|^preview\|^commands\|^panel cursor' "$T/log" 2>/dev/null | tr '\n' '|')
  [ "$got" = "random ban drift|" ] && ok "sidebar: banned: the list, find one by typing, space bans it ($got)" || bad "sidebar bans" "ran: ${got:-nothing}"
  [ -s "$T/shot.png" ] && ok "sidebar: draws (screenshot saved)" || bad "sidebar" "no screenshot"
  # only the sections act: the letters that used to (n p r d u i c b m M) do nothing by accident
  : > "$T/log"
  timeout 40 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall" --test "--keys=??xnprdyuicbmM" --shot="$T/shot2.png" >/dev/null 2>&1
  got=$(grep -v '^json\|^preview\|^commands\|^panel cursor' "$T/log" 2>/dev/null | tr '\n' '|')
  [ -z "$got" ] && [ -s "$T/shot2.png" ] && ok "sidebar: stray letters launch nothing (only the sections act)" || bad "sidebar stray keys" "ran: ${got:-no screenshot}"
  # / finds a setting: Enter goes to it (its section and family open) and runs nothing
  : > "$T/log"
  timeout 40 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall" --test "--keys=/shimmer\\n" --shot="$T/shot4.png" >/dev/null 2>&1
  got=$(grep -v '^json\|^preview\|^commands\|^panel cursor' "$T/log" 2>/dev/null | tr '\n' '|')
  [ -z "$got" ] && [ -s "$T/shot4.png" ] && ok "sidebar: / finds a setting and goes to it, running nothing" || bad "sidebar find" "ran: ${got:-no screenshot}"
  # h: what the line does, in a box above the terminal; h again: gone. Runs nothing (the arrows change values)
  : > "$T/log"
  timeout 40 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall" --test "--keys=/puddle\\nh" --shot="$T/about.png" >/dev/null 2>&1
  timeout 40 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall" --test "--keys=/puddle\\nhh" --shot="$T/about2.png" >/dev/null 2>&1
  got=$(grep -v '^json\|^preview\|^commands\|^panel cursor' "$T/log" 2>/dev/null | tr '\n' '|')
  [ -z "$got" ] && [ -s "$T/about.png" ] && [ -s "$T/about2.png" ] && ! cmp -s "$T/about.png" "$T/about2.png" \
    && ok "sidebar: h shows what the line does, h again hides it, running nothing" || bad "sidebar about" "ran: ${got:-nothing}, or the box did not change the panel"
  # actions › no extension: extend off, for the picture on screen
  : > "$T/log"
  sed 's/d\[\\"random\\"\]=False;/d[\\"random\\"]=False; d[\\"current_ext\\"]=True;/' "$T/wall" > "$T/wall2"; chmod +x "$T/wall2"
  timeout 40 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall2" --test "--keys=/no extension\\nkj\\n" --shot="$T/noext.png" >/dev/null 2>&1
  got=$(grep -v '^json\|^preview\|^commands\|^panel cursor' "$T/log" 2>/dev/null | tr '\n' '|')
  case "$got" in
    "extend off "?*"|") ok "sidebar: no extension turns it off for the picture on screen ($got)";;
    *) bad "sidebar no extension" "ran: ${got:-nothing}";;
  esac
  # a configuration's box (space: in turn) is checked at once and stays so while the
  # command runs (checking one fades the wallpaper first: a second or more), not undone
  # by a refresh meanwhile
  sed 's/^  \*) echo "ok: \$\*" ;;$/  preset) echo "$*" >> '"${T//\//\\/}"'\/log; sleep 5; echo ok ;;\n  *) echo "ok: $*" ;;/' "$T/wall" > "$T/wall4"; chmod +x "$T/wall4"
  got=$(QT_FORCE_STDERR_LOGGING=1 timeout 40 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall4" --test "--keys=\\njlj\\n ............" --shot="$T/slow.png" 2>&1 | grep -o 'sidebar-test: configs .*')
  case "$got" in *"T=turn"*) ok "sidebar: a configuration's box stays checked while its command runs (a refresh does not undo it)" ;;
                 *) bad "sidebar: a slow configuration" "${got:-no answer} ($(grep -c . "$T/wall4") lines in the stand-in)" ;; esac
  # which screen: on an invisible display of two screens (its own bus: your shortcuts are safe),
  # KWin says where each sidebar is. laptop: the first; other: the second; both: one on each
  if command -v kwin_wayland >/dev/null && command -v dbus-run-session >/dev/null; then
    printf 'for (const w of workspace.windowList()) if (w.width === 480) print("LIVWIN " + w.output.name);\n' > "$T/where.js"
    for want in "laptop:Virtual-0" "other:Virtual-1" "both:Virtual-0 Virtual-1"; do
      which=${want%%:*}
      printf '#!/bin/bash\nexport QT_QPA_PLATFORM=wayland QML_XHR_ALLOW_FILE_READ=1\nqml6 %s -- %s --test --screen=%s >/dev/null 2>&1 &\nsleep 6\nid=$(busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting loadScript ss %s where | cut -d" " -f2)\nbusctl --user call org.kde.KWin /Scripting/Script$id org.kde.kwin.Script run\nsleep 1\nkill %%%%1\n' \
        "$HERE/../panel/wall-panel.qml" "$T/wall" "$which" "$T/where.js" > "$T/where.sh"; chmod +x "$T/where.sh"
      K=liv-test-where-$$
      # into a file, not a pipe: helpers the private bus starts outlive KWin and would hold a pipe open
      timeout 60 dbus-run-session -- env WAYLAND_DISPLAY=$K QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kwin_scripting=true" \
        kwin_wayland --virtual --output-count 2 --no-lockscreen --no-global-shortcuts --socket $K --width 1920 --height 1080 \
        --exit-with-session "$T/where.sh" > "$T/where.log" 2>&1 < /dev/null
      got=$(grep -ao 'LIVWIN [A-Za-z0-9-]*' "$T/where.log" | cut -d' ' -f2 | sort | tr '\n' ' ' | sed 's/ $//')
      [ "$got" = "${want#*:}" ] && ok "sidebar: screen $which: on ${got// / and }" || bad "sidebar screen $which" "on: ${got:-none} (want ${want#*:})"
    done
  fi
  # the help section: open it (last line), Enter on a command copies it and runs nothing
  : > "$T/log"
  timeout 40 qml6 "$HERE/../panel/wall-panel.qml" -- "$T/wall" --test "--keys=G\\njjj\\n" --shot="$T/shot3.png" >/dev/null 2>&1
  got=$(grep -v '^json\|^preview\|^commands\|^panel cursor' "$T/log" 2>/dev/null | tr '\n' '|')
  [ -z "$got" ] && [ -s "$T/shot3.png" ] && ok "sidebar: help section lists the commands, Enter copies without running" || bad "sidebar help" "ran: ${got:-no screenshot}"
  rm -rf "$T"
else
  echo "      skipped: needs qml6 and a Wayland session"
fi

echo "== palette"
pal=$(logo-palette "$COLOURED_LOGO")
python3 -I - $pal <<'EOF' && ok "palette: 3 distinct, readable colours" || bad "palette" "got: $pal"
import sys
cols = sys.argv[1:]
assert len(cols) == 3, cols
rgb = [tuple(int(c[i:i+2], 16) for i in (0, 2, 4)) for c in cols]
luma = lambda c: 0.299*c[0] + 0.587*c[1] + 0.114*c[2]
assert all(luma(c) >= 105 for c in rgb), "too dark"
d = lambda a, b: sum((x-y)**2 for x, y in zip(a, b)) ** .5
assert all(d(rgb[i], rgb[j]) >= 49 for i in range(3) for j in range(i+1, 3)), "not distinct"
EOF
printf 'plain\n' > "$OUT/zz-t-plain.txt"
[ -z "$(logo-palette "$OUT/zz-t-plain.txt")" ] && ok "palette: logo without colours gives nothing" || bad "palette plain" "printed colours"
# colour families (logo-palette --hues): a pink in many shades beats a big grey and cream
python3 -I - <<'EOF' && ok "palette --hues: colour families for the chosen logos only; settings file kept" || bad "palette hues" "see above"
import importlib.machinery, os, tempfile, io, contextlib
m = importlib.machinery.SourceFileLoader("lp", os.path.expanduser("~/.local/lib/living-ascii/logo-palette")).load_module()
d = tempfile.mkdtemp()
m.CONF = os.path.join(d, "conf")
cell = lambda c: "\x1b[38;2;%d;%d;%dm#" % c
art = (cell((200, 200, 195)) * 60 + cell((110, 112, 100)) * 50              # cream, grey: the most cells
       + cell((210, 170, 60)) * 30                                            # yellow
       + "".join(cell((180 + 8 * i, 90 + 4 * i, 130 + 5 * i)) * 4 for i in range(8))  # pink, 8 shades
       + "".join(cell((70 + 6 * i, 140 + 6 * i, 80 + 5 * i)) * 4 for i in range(6)))  # green, 6 shades
logo = os.path.join(d, "Three.txt")
open(logo, "w").write(art + "\n")
def run(*a):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        m.main(*a)
    return out.getvalue().split()
hue = lambda h: __import__("colorsys").rgb_to_hsv(*(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)))
before = run(logo)
assert any(hue(c)[1] < 0.18 for c in before), ("usual colours: a grey or cream expected", before)
open(m.CONF, "w").write("max_rows = 45\nkeep = A, B\n")
m.save_hue_names(["Three"])
after = run(logo)
families = sorted(round(hue(c)[0] * 12) % 12 for c in after)
assert len(after) == 3 and all(hue(c)[1] >= 0.18 for c in after), after
assert families in ([1, 4, 11], [0, 1, 4]), (after, families)       # yellow, green, pink
assert run(logo, "Other") == before, "another logo keeps the usual colours"
assert run(os.path.join(d, "Three.txt"), "Three") == after, "--as NAME, as logo-wallpapers calls it"
text = open(m.CONF).read()
assert "max_rows = 45" in text and "keep = A, B" in text and m.hue_names() == ["Three"], text
m.save_hue_names([])
assert m.hue_names() == [] and "palette_hues" not in open(m.CONF).read() and run(logo) == before
EOF

res=$(ffish '
fish_greeting >/dev/null
set -l pal (logo-palette (cat ~/.cache/fastfetch-logo-current-name))
test "$fish_color_command" = "$pal[1]"; and echo cmd_ok
test -f "$STARSHIP_CONFIG"; and echo cfg_ok
starship print-config >/dev/null 2>&1; and echo valid_ok
set -l want (string sub -s 1 -l 2 $pal[1]); set -l r (math 0x$want)
starship prompt --status 0 | string match -q "*38;2;$r;*"; and echo prompt_ok
echo pid=$fish_pid')
pid=$(echo "$res" | sed -n 's/^pid=//p')
for k in cmd cfg valid prompt; do
  echo "$res" | grep -q "^${k}_ok" && ok "greeting palette: $k" || bad "greeting palette: $k" "missing"
done
[ ! -e ~/.cache/logo-palette/starship-$pid.toml ] && ok "palette file removed when shell closes" || bad "palette cleanup" "file left behind"
res=$(ffish "__logo_apply_palette $OUT/zz-t-plain.txt; echo \"[\$fish_color_command][\$STARSHIP_CONFIG][\$EZA_COLORS]\"")
[ "$res" = "[][][]" ] && ok "logo without colours -> normal look" || bad "plain fallback" "$res"

# command output
r1=$(printf '%d;%d;%d' 0x${pal:0:2} 0x${pal:2:2} 0x${pal:4:2})
res=$(ffish "__logo_apply_palette $COLOURED_LOGO; echo \$EZA_COLORS; echo \$LS_COLORS; echo \$GREP_COLORS")
echo "$res" | sed -n 1p | grep -q "di=1;38;2;$r1" && echo "$res" | sed -n 2p | grep -q "di=1;38;2;$r1" && echo "$res" | sed -n 3p | grep -q "ms=1;38;2;$r1" \
  && ok "output colours set for eza, ls and grep" || bad "output colour variables" "$res"
mkdir -p "$OUT/zz-t-ezadir/zz-t-sub"
ffish "__logo_apply_palette $COLOURED_LOGO; eza -al --color=always $OUT/zz-t-ezadir" | grep -q "38;2;${r1}m.*zz-t-sub" \
  && ok "ls (eza) shows folders in the logo colour" || bad "eza colours" "folder not in palette colour"
rm -rf "$OUT/zz-t-ezadir"
brightest=$(python3 -I -c "import sys; c=sys.argv[1:]; print(max(c, key=lambda h: .299*int(h[:2],16)+.587*int(h[2:4],16)+.114*int(h[4:],16)))" $pal)
script -qc "fish -i -c '__logo_apply_palette $COLOURED_LOGO'" /dev/null | grep -q $'\e]10;#'"$brightest" \
  && ok "terminal text colour set to the brightest palette colour" || bad "terminal text colour" "no OSC 10 code"
fish -c "__logo_apply_palette $COLOURED_LOGO" | grep -q $'\e]' && bad "no codes outside a terminal" "codes printed" || ok "no terminal codes sent to scripts or pipes"
printf 'plain\n' > "$OUT/zz-t-plain.txt"
script -qc "fish -i -c '__logo_apply_palette $OUT/zz-t-plain.txt'" /dev/null | grep -q $'\e]110' \
  && ok "logo without colours resets the terminal text colour" || bad "terminal colour reset" "no OSC 110 code"
err=$(fish -c "__logo_apply_palette $COLOURED_LOGO; __logo_apply_palette $COLOURED_LOGO" 2>&1 >/dev/null)
[ -z "$err" ] && ok "palette runs without error messages (first and repeated run)" || bad "palette error messages" "$err"
res=$(fish -c "__logo_apply_palette $COLOURED_LOGO; git -C $HERE/.. -c color.ui=always log -1 --oneline --decorate; set -n | string match -r 'GIT_CONFIG_\w+' | count; __logo_apply_palette $OUT/zz-t-plain.txt; set -n | string match -r 'GIT_CONFIG_\w+' | count" 2>&1)
echo "$res" | grep -q "38;2;$r1" && [ "$(echo "$res" | tail -2 | head -1)" -gt 1 ] && [ "$(echo "$res" | tail -1)" = 0 ] \
  && ok "git uses logo colours, and a logo without colours removes them" || bad "git colours" "$res"
rm -f "$OUT/zz-t-plain.txt"

# only colours from the image: every colour code printed must be a palette colour
T=$(mktemp -d)
( cd "$T" && mkdir dir && git init -q && git config user.email t@t && git config user.name t \
  && echo 'print(1)' > a.py && echo '{}' > package.json && printf '[package]\nname="x"\n' > Cargo.toml \
  && touch img.png arc.zip && echo x > run.sh && chmod +x run.sh && ln -s a.py link && ln -s nowhere broken \
  && mkfifo pipe && git add a.py && git commit -qm x && git tag v1 && git checkout -qb side && echo s > s.txt && git add s.txt \
  && git commit -qm side && git checkout -q - && echo m > m.txt && git add m.txt && git commit -qm main \
  && git merge -q --no-edit side && git stash -q -u 2>/dev/null; printf 'y \n' >> a.py && echo new > staged.txt && git add staged.txt \
  && echo u > untracked.txt && git update-ref refs/remotes/origin/main HEAD~1 && git branch -q -u origin/main )
G="git -C $T -c color.ui=always"
for what in "eza -al --color=always --group-directories-first --icons=always $T" "eza -al --git --color=always $T" \
            "command ls -la --color=always $T" "grep -rn --color=always print $T" \
            "cd $T; env STARSHIP_SHELL=fish starship prompt --status 0" "cd $T; env STARSHIP_SHELL=fish starship prompt --status 1 --cmd-duration 5000" \
            "$G status" "$G status -sb" "$G diff" "$G diff --cached --stat" "$G diff HEAD~2 --color-moved --word-diff" \
            "$G log --graph --decorate --all --oneline" "$G log -p -1" "$G branch -avv" "$G grep -n -p print" "$G show --stat v1" \
            "$G stash list" "$G blame a.py"; do
  r=$(ffish "__logo_apply_palette $COLOURED_LOGO; $what" | python3 -I "$CHECK" $pal)
  name=${what//$T/DIR}; name=${name/git -C DIR -c color.ui=always/git}; name=${name%% DIR*}
  [ "$r" = OK ] && ok "only image colours: $name" || bad "only image colours: $name" "$r"
done
rm -rf "$T"
r=$(ffish "__logo_apply_palette $COLOURED_LOGO; for v in (set -n | string match -r '^fish_(pager_)?color_.*'); echo \$\$v; end" \
    | tr ' ' '\n' | grep -v -e '^-' -e '^normal$' -e '^$' | grep -v -x -F "$(printf '%s\n' $pal)")
[ -z "$r" ] && ok "only image colours: fish settings" || bad "only image colours: fish settings" "$r"
r=$(script -qc "fish -c '__logo_apply_palette $COLOURED_LOGO; fastfetch --logo none --pipe false \$__logo_fastfetch_colors'" /dev/null | python3 -I "$CHECK" $pal)
[ "$r" = OK ] && ok "only image colours: system information next to the logo" || bad "only image colours: system information" "$r"
wide=$(script -qc "stty cols 220; fish -i -c fish_greeting" /dev/null 2>/dev/null | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g; s/\x1b\][^\x07]*\x07//g; s/\r//g')
narrow=$(script -qc "stty cols 100; fish -i -c fish_greeting" /dev/null 2>/dev/null | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g; s/\x1b\][^\x07]*\x07//g; s/\r//g')
echo "$wide" | grep -q 'OS: ' && ! echo "$narrow" | grep -q 'OS: ' \
  && ok "greeting: information beside the logo when wide, logo only when narrow" || bad "greeting layout" "wide has OS: $(echo "$wide" | grep -c 'OS: '), narrow has OS: $(echo "$narrow" | grep -c 'OS: ')"
long=$(echo "$narrow" | awk '{ if (length($0) > 100) n++ } END { print n+0 }')
[ "$long" = 0 ] && ok "greeting: nothing wider than a 100-column window" || bad "greeting width" "$long lines too wide"
rm -f "$OUT/zz-t-plain.txt"

echo "== fish commands"
res=$(ffish 'fish_greeting >/dev/null; echo (basename (cat ~/.cache/fastfetch-logo-current-name) .txt); __liv_logo_name')
[ "$(echo "$res" | sed -n 1p)" = "$(echo "$res" | sed -n 2p)" ] && ok "__liv_logo_name matches the logo shown" || bad "__liv_logo_name" "$res"

res=$(ffish 'fish_greeting >/dev/null; set a (__liv_logo_name); __liv_logo_next >/dev/null; set b (__liv_logo_name); __liv_logo_prev >/dev/null; set c (__liv_logo_name); __liv_logo_prev >/dev/null; __liv_logo_next >/dev/null; set d (__liv_logo_name); echo $a $b $c $d')
set -- $res
[ "$1" = "$3" ] && [ "$1" = "$4" ] && [ "$1" != "$2" ] && ok "__liv_logo_next / __liv_logo_prev move one step and back" || bad "next/prev" "$res"

n=$(find "$OUT" -maxdepth 1 -name '*.txt' | wc -l)
first=$(find "$OUT" -maxdepth 1 -name '*.txt' | sort | head -1 | xargs -d '\n' basename -s .txt)
last=$(find "$OUT" -maxdepth 1 -name '*.txt' | sort | tail -1 | xargs -d '\n' basename -s .txt)
echo $(( n - 1 )) > ~/.cache/fastfetch-logo-index
res=$(ffish 'fish_greeting >/dev/null; set a (__liv_logo_name); __liv_logo_next >/dev/null; set b (__liv_logo_name); __liv_logo_prev >/dev/null; set c (__liv_logo_name); echo "$a|$b|$c"')
[ "$res" = "$last|$first|$last" ] && ok "next/prev wrap around the ends" || bad "wrap-around" "got $res, expected $last|$first|$last"

out=$(echo q | ffish __liv_logo_browse 2>&1 | sed 's/\x1b\[[?0-9;]*[a-zA-Z]//g')
echo "$out" | grep -q "\[1/$n\]" && ok "__liv_logo_browse shows [1/$n] and quits on q" || bad "__liv_logo_browse" "no counter in output"
# __liv_logo_browse --since / --last: test logos with known ages
for a in "10 minutes" "5 hours" "3 days" "20 days"; do
  f="$OUT/zz-t-age-${a// /}.txt"; echo "$a" > "$f"; touch -d "$a ago" "$f"
done
shown(){ (yes '' | head -200) | ffish "__liv_logo_browse $1" 2>&1 | sed 's/\x1b\[[?0-9;]*[a-zA-Z]//g' | grep -o '^\[[0-9]*/[0-9]*\] [^ ]*' | sed 's/^\[[0-9]*\/[0-9]*\] //'; }
want(){ got=$(shown "$1" | grep '^zz-t-age-' | tr '\n' ' '); [ "$got" = "$2" ] && ok "__liv_logo_browse $1 -> $3" || bad "__liv_logo_browse $1" "got '$got', wanted '$2'"; }
want "--since 30m" "zz-t-age-10minutes " "minutes"
want "--since 1h"  "zz-t-age-10minutes " "an hour"
want "--since 6h"  "zz-t-age-10minutes zz-t-age-5hours " "hours, newest first"
want "--since 4d"  "zz-t-age-10minutes zz-t-age-5hours zz-t-age-3days " "days"
want "--since 2w"  "zz-t-age-10minutes zz-t-age-5hours zz-t-age-3days " "weeks"
t=$(date -d 'today 00:05' +%s); [ "$(date +%s)" -gt $((t + 60)) ] && { touch -d 'today 00:05' "$OUT/zz-t-age-early.txt"; e=$(shown "--since today" | grep -c -x 'zz-t-age-early'); rm -f "$OUT/zz-t-age-early.txt"; [ "$e" = 1 ] && ok "__liv_logo_browse --since today starts at midnight" || bad "__liv_logo_browse --since today" "logo from 00:05 not shown"; }
touch -d 'yesterday 00:05' "$OUT/zz-t-age-yday.txt"; e=$(shown "--since yesterday" | grep -c -x 'zz-t-age-yday'); rm -f "$OUT/zz-t-age-yday.txt"
[ "$e" = 1 ] && ok "__liv_logo_browse --since yesterday starts at midnight" || bad "__liv_logo_browse --since yesterday" "logo from yesterday 00:05 not shown"
want "--since '4 days ago'" "zz-t-age-10minutes zz-t-age-5hours zz-t-age-3days " "date words"
want "--since $(date -d '10 days ago' +%F)" "zz-t-age-10minutes zz-t-age-5hours zz-t-age-3days " "a calendar date"
newest=$(ls -t "$OUT"/*.txt | head -3 | xargs -n1 basename | sed 's/\.txt$//' | tr '\n' ' ')
got=$(shown "--last 3" | tr '\n' ' ')
[ "$got" = "$newest" ] && ok "__liv_logo_browse --last 3 -> the 3 newest logos, newest first" || bad "__liv_logo_browse --last 3" "got '$got', wanted '$newest'"
got=$(shown "--since 30d --last 3" | tr '\n' ' ')
[ "$got" = "$newest" ] && ok "__liv_logo_browse --since and --last together" || bad "__liv_logo_browse --since 30d --last 3" "got '$got'"
older=$(shown "--since 6h" | grep -c -x 'zz-t-age-20days')
[ "$older" = 0 ] && ok "__liv_logo_browse --since leaves out older logos" || bad "__liv_logo_browse --since 6h" "20-day-old logo shown"
out=$(echo q | ffish "__liv_logo_browse --since 1h" 2>&1 | sed 's/\x1b\[[?0-9;]*[a-zA-Z]//g')
echo "$out" | grep -q -E 'added (just now|[0-9]+ min ago)' && ok "__liv_logo_browse --since shows when each logo was added" || bad "added time" "no 'added ...' line"
for badarg in "--since soon-ish" "--last 0" "--last x"; do
  ffish "__liv_logo_browse $badarg" >/dev/null 2>&1 </dev/null; rc=$?
  [ $rc = 2 ] && ok "__liv_logo_browse $badarg is refused with a message" || bad "__liv_logo_browse $badarg" "exit $rc"
done
out=$(ffish "__liv_logo_browse --since tomorrow" 2>&1 </dev/null); rc=$?
[ $rc = 1 ] && echo "$out" | grep -q 'No logos added' && ok "__liv_logo_browse with nothing in the time range says so" || bad "empty range" "exit $rc: $out"
ffish "__liv_logo_browse --help" </dev/null | grep -q -- '--since 2h' && ok "__liv_logo_browse --help explains the flags" || bad "__liv_logo_browse --help" "no usage text"
rm -f "$OUT"/zz-t-age-*.txt

# keys inside __liv_logo_browse: three test logos, newest first with --last 3
for i in 1 2 3; do cp "$COLOURED_LOGO" "$OUT/zz-t-br$i.txt"; cp "$SQUARE" "$DONE/zz-t-br$i.jpg"; touch -d "-$((4 - i)) sec" "$OUT/zz-t-br$i.txt"; done
logo-wallpapers >/dev/null
seq3(){ printf "$1" | ffish "__liv_logo_browse --last ${2:-3}" 2>&1 | sed 's/\x1b\[[?0-9;]*[a-zA-Z]//g' | grep -o '^\[[0-9]*/[0-9]*\] [^ ]*' | tr '\n' ' '; }
got=$(seq3 'n\np\nn\nn\nq\n')
[ "$got" = "[1/3] zz-t-br3 [2/3] zz-t-br2 [1/3] zz-t-br3 [2/3] zz-t-br2 [3/3] zz-t-br1 " ] \
  && ok "__liv_logo_browse: n = next, p = previous" || bad "__liv_logo_browse n/p" "got '$got'"
got=$(seq3 'p\nq\n'); [ "$got" = "[1/3] zz-t-br3 [1/3] zz-t-br3 " ] && ok "__liv_logo_browse: p on the first one stays there" || bad "__liv_logo_browse p at start" "got '$got'"
# a stand-in folder of programs (__liv_lib) whose wall only records: the real desktop is never touched
FAKE=$(mktemp -d); mkdir "$FAKE/lib"
for p in "$HOME"/.local/lib/living-ascii/*; do ln -s "$p" "$FAKE/lib/$(basename "$p")"; done
rm "$FAKE/lib/wall"
printf '#!/bin/sh\necho "$*" >> %s/calls\n[ "$1" = name ] && echo "liv: off"\nexit 0\n' "$FAKE" > "$FAKE/lib/wall"; chmod +x "$FAKE/lib/wall"
printf 'n\nw\nq\n' | COLUMNS=80 fish -c "function __liv_lib; echo $FAKE/lib; end; __liv_logo_browse --last 3" >/dev/null 2>&1
grep -qx 'on' "$FAKE/calls" && grep -qx 'set zz-t-br2' "$FAKE/calls" \
  && ok "__liv_logo_browse: w shows the logo's wallpaper on the desktop (starting the slideshow if off)" || bad "__liv_logo_browse w" "calls: $(tr '\n' ';' < "$FAKE/calls")"
rm -rf "$FAKE"
out=$(printf 'c\nn\nc\nq\n' | KONSOLE_VERSION=1 ffish "__liv_logo_browse --last 3" 2>&1)
[ "$(printf '%s' "$out" | grep -c $'\e_Ga=T,f=100')" = 2 ] && printf '%s' "$out" | grep -q 'zz-t-br2   terminal: yes   desktop: yes' \
  && ok "__liv_logo_browse: c = compare, stays on for the next logo, c again goes back" || bad "__liv_logo_browse c" "no picture or status"
python3 -I - <<'EOF' && ok "logo-compare: terminal logo beside the whole desktop screen, real proportions" || bad "logo-compare picture" "see above"
import os, subprocess, struct, tempfile
out = tempfile.mktemp(suffix=".png")
subprocess.run([os.path.expanduser("~/.local/lib/living-ascii/logo-compare"), "zz-t-br1", "--png", out], check=True)
w, h = struct.unpack(">II", open(out, "rb").read()[16:24])
os.remove(out)
# the desktop panel is a whole 1920x1080 screen; the logo panel (40 rows x 80 columns) is narrower
assert 1920 + 300 < w < 1920 * 2 and 1080 < h < 1300, (w, h)
EOF
out=$(printf 'o\nn\no\nq\n' | KONSOLE_VERSION=1 ffish "__liv_logo_browse --last 3" 2>&1)
[ "$(printf '%s' "$out" | grep -c $'\e_Ga=T,f=100')" = 2 ] && printf '%s' "$out" | grep -q 'zz-t-br3   terminal: yes' \
  && ok "__liv_logo_browse: o = original photo, stays on for the next one, o again goes back" || bad "__liv_logo_browse o" "no photo shown"
python3 -I - "$SQUARE" <<'EOF' && ok "logo-compare --photo: the photo at its own size, name above" || bad "logo-compare --photo" "see above"
import os, subprocess, struct, sys, tempfile
out = tempfile.mktemp(suffix=".png")
subprocess.run([os.path.expanduser("~/.local/lib/living-ascii/logo-compare"), "zz-t-br3", "--photo", "--png", out], check=True)
w, h = struct.unpack(">II", open(out, "rb").read()[16:24]); os.remove(out)
assert (w, h) == (400, 236 + 48), (w, h)      # 236x236 photo, at least 400 wide for its name, + label
EOF
printf 'x\n' > "$OUT/zz-t-nophoto.txt"
logo-compare zz-t-nophoto --photo 2>&1 | grep -q 'No photo for zz-t-nophoto' && ok "logo-compare --photo: says when there is no photo" || bad "no photo" "no message"
rm -f "$OUT/zz-t-nophoto.txt"
got=$(printf 'n\np\nq\n' | ffish "__liv_logo_browse zz-t-br2" 2>&1 | sed 's/\x1b\[[?0-9;]*[a-zA-Z]//g' | grep -o '^\[[0-9]*/[0-9]*\] zz-t-br[0-9]' | sed 's/^\[[0-9]*\/[0-9]*\] //' | tr '\n' ' ')
[ "$got" = "zz-t-br2 zz-t-br3 zz-t-br2 " ] && ok "__liv_logo_browse NAME: starts at that logo, n/p continue from there" || bad "__liv_logo_browse NAME" "got '$got'"
got=$(printf 'q\n' | ffish "__liv_logo_browse --last 3 ZZ-T-BR3" 2>&1 | sed 's/\x1b\[[?0-9;]*[a-zA-Z]//g' | grep -o '^\[[0-9]*/[0-9]*\] [^ ]*')
[ "$got" = "[1/3] zz-t-br3" ] && ok "__liv_logo_browse NAME: any case, combined with --last" || bad "__liv_logo_browse NAME --last" "got '$got'"
out=$(ffish "__liv_logo_browse zz-t-br" 2>&1); [ $? -ne 0 ] && printf '%s' "$out" | grep -q 'matches 3 logos' && ok "__liv_logo_browse NAME: several matches are listed" || bad "__liv_logo_browse ambiguous" "$out"
out=$(ffish "__liv_logo_browse zz-t-none" 2>&1); [ $? -ne 0 ] && printf '%s' "$out" | grep -q "no logo called 'zz-t-none'" && ok "__liv_logo_browse NAME: unknown name says so" || bad "__liv_logo_browse unknown" "$out"
got=$(seq3 'b\nq\n')
[ ! -e "$OUT/zz-t-br3.txt" ] && [ ! -e "$DONE/zz-t-br3.jpg" ] && [ ! -e "$WALLS"/zz-t-br3.png ] && [ "$got" = "[1/3] zz-t-br3 [1/2] zz-t-br2 " ] \
  && ok "__liv_logo_browse: b removes from both, then shows the next one" || bad "__liv_logo_browse b" "got '$got'"
got=$(seq3 'd\nq\n' 2)
[ ! -e "$OUT/zz-t-br2.txt" ] && [ -e "$WALLS"/zz-t-br2.png ] && [ "$got" = "[1/2] zz-t-br2 [1/1] zz-t-br1 " ] \
  && ok "__liv_logo_browse: d removes from the terminal only" || bad "__liv_logo_browse d" "got '$got'"
ffish "wall drop zz-t-br2" >/dev/null 2>&1

# wall browse: the same, for the wallpapers (including those no longer in the terminal)
for i in 1 2 3; do cp "$COLOURED_LOGO" "$OUT/zz-t-wb$i.txt"; cp "$SQUARE" "$DONE/zz-t-wb$i.jpg"; sleep 0.1; done
logo-wallpapers >/dev/null; ffish "__liv_logo_drop zz-t-wb1" >/dev/null
wb(){ printf "$1" | wall browse $2 2>&1 | sed 's/\x1b_G[^\x1b]*\x1b\\//g; s/\x1b\[[?0-9;]*[a-zA-Z]//g' | grep -a -o '^\[[0-9]*/[0-9]*\] [^ ]*   terminal: [a-z]*' | tr '\n' ';'; }
got=$(wb 'n\np\nq\n' "--last 3")
[ "$got" = "[1/3] zz-t-wb3   terminal: yes;[2/3] zz-t-wb2   terminal: yes;[1/3] zz-t-wb3   terminal: yes;" ] \
  && ok "wall browse: n = next, p = previous, newest first with --last" || bad "wall browse n/p" "got '$got'"
got=$(wb 'q\n' "--desktop-only --last 3"); case "$got" in "[1/3] zz-t-wb1   terminal: no;") ok "wall browse --desktop-only: the wallpapers no longer in the terminal";; *) bad "wall browse --desktop-only" "got '$got'";; esac
printf 'c\nq\n' | wall browse --desktop-only --last 1 2>&1 | grep -q 'nothing to compare' && ok "wall browse: c says when there is no terminal version" || bad "wall browse c" "no message"
got=$(wb 'q\n' "zz-t-wb2"); case "$got" in *"] zz-t-wb2   terminal: yes;") ok "wall browse NAME: starts at that wallpaper";; *) bad "wall browse NAME" "got '$got'";; esac
out=$(wall browse zz-t-wb 2>&1); [ $? -ne 0 ] && printf '%s' "$out" | grep -q 'matches 3 wallpapers' && ok "wall browse NAME: several matches are listed" || bad "wall browse ambiguous" "$out"
out=$(printf 'o\nq\n' | KONSOLE_VERSION=1 wall browse --desktop-only --last 1 2>&1)
printf '%s' "$out" | grep -q $'\e_Ga=T,f=100' && ok "wall browse: o = original photo" || bad "wall browse o" "no photo shown"
printf 'r\nq\n' | wall browse --desktop-only --last 1 >/dev/null 2>&1
[ -e "$OUT/zz-t-wb1.txt" ] && ok "wall browse: r puts it back in the terminal" || bad "wall browse r" "logo not back"
printf 'd\nq\n' | wall browse --last 3 >/dev/null 2>&1
[ -e "$OUT/zz-t-wb3.txt" ] && [ ! -e "$WALLS"/zz-t-wb3.png ] && ok "wall browse: d removes from the desktop only" || bad "wall browse d" "wrong files"
printf 'b\nq\n' | wall browse --last 3 >/dev/null 2>&1
[ ! -e "$OUT/zz-t-wb2.txt" ] && [ ! -e "$WALLS"/zz-t-wb2.png ] && [ ! -e "$DONE/zz-t-wb2.jpg" ] && ok "wall browse: b removes from both" || bad "wall browse b" "wrong files"
ffish "__liv_drop_both zz-t-wb1" >/dev/null 2>&1; ffish "__liv_drop_both zz-t-wb3" >/dev/null 2>&1
rm -f "$OUT"/zz-t-wb*.txt "$DONE"/zz-t-wb*.jpg
rm -f "$OUT"/zz-t-br*.txt "$DONE"/zz-t-br*.jpg; logo-wallpapers >/dev/null

echo "== drop: terminal only, desktop only, both; undo, restore"
PICS=$WALLS
DESKJ=~/.local/share/fastfetch-ascii-art-terminal-theme/desktop.json
cp "$COLOURED_LOGO" "$OUT/zz-t-a.txt"; cp "$SQUARE" "$DONE/zz-t-a.jpg"; cp "$SQUARE" "$DONE/zz-t-a-1.jpg"
cp "$SQUARE" "$DONE/zz-t-ab.jpg"   # similar name, must not be touched
logo-wallpapers >/dev/null
has(){ for f in "$@"; do [ -e "$f" ] || return 1; done; }
hasnt(){ for f in "$@"; do [ ! -e "$f" ] || return 1; done; }
A=("$OUT/zz-t-a.txt"); P=("$DONE/zz-t-a.jpg" "$DONE/zz-t-a-1.jpg"); W=("$PICS/zz-t-a.png")

ffish "__liv_logo_drop $OUT/zz-t-a.txt" >/dev/null
hasnt "${A[@]}" && has "${P[@]}" "${W[@]}" "$DONE/zz-t-ab.jpg" \
  && ok "__liv_logo_drop: terminal logo gone, wallpaper and photo stay" || bad "__liv_logo_drop" "wrong files"
logo-wallpapers >/dev/null; has "${W[@]}" && ok "the wallpaper of a dropped logo survives later updates" || bad "desktop-only" "wallpaper removed"
logo-undo >/dev/null
has "${A[@]}" "${P[@]}" "${W[@]}" && cmp -s "$OUT/zz-t-a.txt" "$COLOURED_LOGO" && ! grep -q zz-t-a "$DESKJ" \
  && ok "logo-undo brings the logo back" || bad "undo __liv_logo_drop" "not back"
logo-undo >/dev/null 2>&1; [ $? -ne 0 ] && ok "second logo-undo has nothing to do" || bad "second undo" "returned success"

ffish "wall drop zz-t-a" >/dev/null
has "${A[@]}" "${P[@]}" && hasnt "${W[@]}" && ok "wall drop: wallpaper gone, terminal logo and photo stay" || bad "wall drop" "wrong files"
logo-wallpapers --all >/dev/null; hasnt "${W[@]}" && ok "a dropped wallpaper is not drawn again" || bad "wall drop" "redrawn"
logo-undo >/dev/null; has "${W[@]}" && ok "logo-undo brings the wallpaper back" || bad "undo wall drop" "not back"

ffish "__liv_drop_both zz-t-a" >/dev/null
hasnt "${A[@]}" "${P[@]}" "${W[@]}" && has "$DONE/zz-t-ab.jpg" && ok "__liv_drop_both: logo, wallpaper and photos gone, similar names kept" || bad "__liv_drop_both" "wrong files"
[ "$(ls "$TRASH/info" | grep -c '^zz-t-a\(-1\)\?\.\(txt\|jpg\)\.trashinfo$')" = 3 ] && ok "dropped files are in the Trash" || bad "drop to Trash" "not 3 Trash entries"
logo-undo >/dev/null; has "${A[@]}" "${P[@]}" "${W[@]}" && ok "logo-undo after __liv_drop_both brings everything back" || bad "undo __liv_drop_both" "not back"

ffish "__liv_logo_drop zz-t-a" >/dev/null; ffish "wall drop zz-t-a" >/dev/null
hasnt "${A[@]}" "${P[@]}" "${W[@]}" && ok "dropped from one side, then the other: the photo goes too" || bad "drop one then other" "photo kept"
ffish "wall restore zz-t-a" >/dev/null
has "${P[@]}" "${W[@]}" && hasnt "${A[@]}" && ok "wall restore: wallpaper back, terminal logo not" || bad "wall restore" "wrong files"
logo-restore zz-t-a >/dev/null
has "${A[@]}" "${P[@]}" "${W[@]}" && ! grep -q zz-t-a "$DESKJ" && ok "logo-restore: the terminal logo is back too" || bad "logo-restore after wall restore" "wrong files"
ffish "__liv_logo_drop zz-t-nosuch" >/dev/null 2>&1; [ $? -ne 0 ] && ok "dropping an unknown name fails cleanly" || bad "drop unknown" "returned success"

while read -r line; do case "$line" in PASS*) ok "${line#PASS  }";; *) bad "${line#FAIL  }" "default target";; esac; done < <(python3 -I - <<'EOF'
import importlib.machinery, os, sys
m = importlib.machinery.SourceFileLoader("ad", os.path.expanduser("~/.local/lib/living-ascii/art-drop")).load_module()
L = m.LOGOS
def t(where, shell, desk, want, text):
    os.environ["__logo_current"] = f"{L}/{shell}.txt" if shell else ""
    m.desk_current = lambda: (desk, None if desk else "the desktop is not showing a logo wallpaper")
    try: got = m.default_name(where)
    except SystemExit as e: got = "ERR:" + str(e)
    ok = got.startswith(want) if want.startswith("ERR") else got == want
    print(("PASS  " if ok else "FAIL  ") + text + ("" if ok else f" (got {got})"))
t("shell", "zz-t-a", "zz-t-ab", "zz-t-a", "no name: __liv_logo_drop takes this terminal's logo")
t("shell", "zz-t-gone", None, "ERR:The logo in this terminal (zz-t-gone) is already removed", "no name: __liv_logo_drop says when this terminal's logo is already gone")
t("desk", "zz-t-a", "zz-t-a", "zz-t-a", "no name: wall drop takes what Plasma really shows")
t("desk", "zz-t-a", None, "ERR:Cannot tell which wallpaper", "no name: wall drop refuses when the desktop is not a logo wallpaper")
t("both", "zz-t-a", "zz-t-a", "zz-t-a", "no name: __liv_drop_both when terminal and desktop agree")
t("both", "zz-t-a", "zz-t-ab", "ERR:This terminal shows zz-t-a but the desktop shows zz-t-ab", "no name: __liv_drop_both refuses to guess when they differ")
t("both", "zz-t-a", None, "zz-t-a", "no name: __liv_drop_both with the slideshow off takes the terminal's logo")
EOF
)
cp "$COLOURED_LOGO" "$OUT/zz-t-b.txt"; cp "$SQUARE" "$DONE/zz-t-b.jpg"
ffish "__liv_drop_both zz-t-a" >/dev/null
ffish "__liv_drop_both zz-t-b" >/dev/null       # undo would now only bring back b
logo-restore | grep -q '^zz-t-a ' && ok "logo-restore lists dropped logos" || bad "restore list" "zz-t-a not listed"
logo-restore zz-t-a >/dev/null
has "${A[@]}" "${P[@]}" "${W[@]}" && hasnt "$OUT/zz-t-b.txt" \
  && ok "logo-restore brings back an older drop by name, wallpaper included" || bad "logo-restore" "files not back"
logo-restore zz-t-nosuch >/dev/null 2>&1; [ $? -ne 0 ] && ok "logo-restore unknown name fails cleanly" || bad "restore unknown" "returned success"

echo "== the living wallpaper takes a picture with its own settings"
QTR=$(command -v qmltestrunner6 || command -v qmltestrunner || ls /usr/lib/qt6/bin/qmltestrunner 2>/dev/null)
if [ -n "$QTR" ]; then
  out=$(QT_QPA_PLATFORM=offscreen timeout 60 "$QTR" -input "$HERE/tst_receive.qml" 2>&1)
  echo "$out" | grep -q '^Totals: [0-9]* passed, 0 failed' \
    && ok "a picture with the settings it carries (puddle, extend), whatever order Plasma hands them in" \
    || { echo "$out" | grep -E 'FAIL|Actual|Expected|Loc'; bad "a picture with its settings" "see above"; }
else
  echo "      SKIP  (qmltestrunner not installed)"
fi

echo "== smoothness of the living wallpaper (on an invisible screen, a few minutes)"
kwin_keys() { busctl --user call org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component isActive 2>/dev/null; }
KWIN_KEYS_BEFORE=$(kwin_keys)
while read -r line; do
  case "$line" in
    PASS*) ok "${line#PASS  }";;
    FAIL*) bad "${line#FAIL  }" "see above";;
    SKIP*) echo "      ${line#SKIP  }";;
    "EXIT  0"|"EXIT  1") ;;
    EXIT*) bad "smoothness tests" "the test script stopped (${line}): see the error above";;
    *) echo "      $line";;
  esac
done < <(python3 -I "$HERE/smooth.py" 2>&1; echo "EXIT  $?")
if [ "$KWIN_KEYS_BEFORE" = "b true" ]; then   # the invisible screen left your KWin's shortcuts alone
  [ "$(kwin_keys)" = "b true" ] && ok "smoothness: your KWin's shortcuts (alt+tab...) still on after it" \
    || bad "smoothness: your KWin's shortcuts" "turned off by the invisible screen (alt+tab dead)"
fi

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
