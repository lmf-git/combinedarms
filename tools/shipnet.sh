#!/bin/sh
# One starship between two copies of the game: the host flies it with the
# client aboard, then the client flies it with the host aboard
# (`SessionTests`, --shipnet). Says what each saw, and how far apart the two had
# the ship and the men in it.
#
#   tools/shipnet.sh [OUT]          OUT defaults to /tmp/shipnet
#   GODOT=/path/to/Godot WINDOWS=1 tools/shipnet.sh     to watch it
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT="${1:-/tmp/shipnet}"
PORT="${PORT:-27115}"
MODE="--headless"
[ -n "$WINDOWS" ] && MODE="--resolution 960x600"
mkdir -p "$OUT"
rm -f "$OUT"/host.log "$OUT"/join.log
"$GODOT" $MODE --path . -- --preset=starship --netport=$PORT --shipnet=host > "$OUT/host.log" 2>&1 &
HOST=$!
# the host has to be listening before the client asks
while kill -0 $HOST 2>/dev/null && ! grep -q "hosting, in the seat" "$OUT/host.log"; do sleep 0.3; done
"$GODOT" $MODE --path . -- --preset=starship --netport=$PORT --shipnet=join > "$OUT/join.log" 2>&1 &
JOIN=$!
wait $JOIN || true
wait $HOST || true
python3 - "$OUT" <<'EOF'
import bisect, re, sys
out = sys.argv[1]
num = r'(-?[\d.]+|inf)'
pat = re.compile(r'\] (\w+) at w=([\d.]+) s=([-\d.]+),([-\d.]+),([-\d.]+) v=([\d.]+) clock=([-\d.]+) away=(.*?) keeper=(\d+) me=(.*?) other=(.*)$')
def vec(t):
    return None if 'n' in t else tuple(float(v) for v in t.strip('()').split(','))
def read(name):
    rows = []
    for line in open(f"{out}/{name}.log", errors="replace"):
        if re.search(r'\] \w+ (ok|BAD|RESULT)', line) or "SCRIPT ERROR" in line:
            print(line.strip())
        m = pat.search(line)
        if m:
            rows.append(dict(w=float(m[2]), s=tuple(float(m[i]) for i in (3, 4, 5)), v=float(m[6]), clock=float(m[7]),
                             away=m[8], keeper=m[9], me=vec(m[10]), other=vec(m[11])))
    return rows
host, join = read("host"), read("join")
def apart(a, b):
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5
ws = [r["w"] for r in host]
n = late = 0
worst_t = worst_m = 0.0
for j in join:
    i = bisect.bisect_left(ws, j["w"])
    if i == 0 or i >= len(ws):
        continue
    a, b = host[i - 1], host[i]
    f = (j["w"] - a["w"]) / max(b["w"] - a["w"], 1e-6)
    if b["w"] - a["w"] > 0.6 or not (a["away"] == b["away"] == j["away"] == "") or not a["keeper"] == b["keeper"] == j["keeper"]:
        continue
    if apart(a["s"], b["s"]) > 50 + 2 * max(a["v"], b["v"]) * (b["w"] - a["w"]):
        continue                      # put somewhere else between the two
    at = tuple(x + (y - x) * f for x, y in zip(a["s"], b["s"]))
    d = apart(at, j["s"])
    if d > 1e5:
        continue                      # the same jump, one packet later
    n += 1
    # apart in the ship's own time: how far behind the one is
    if j["v"] > 5:
        worst_t = max(worst_t, d / j["v"])
    else:
        late = max(late, d)
    for p, q in ((j["me"], (a["other"], b["other"])), (j["other"], (a["me"], b["me"]))):
        if p and q[0] and q[1]:
            worst_m = max(worst_m, apart(p, tuple(x + (y - x) * f for x, y in zip(*q))))
print(f"{n} moments compared: the ship no more than {worst_t * 1000:.0f} ms of flight apart, {late:.2f} m at rest; a man in it {worst_m:.2f} m")
EOF
