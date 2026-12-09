#!/usr/bin/env python3
"""Render the first cycles of tb_divider_top (N = 4) from its VCD as a PNG,
for side-by-side comparison with Figure 10 of the architecture document
(7 / 2 = 3 r 1 in 8 busy cycles, then 5 / 0).
Usage: python3 sim/plot_wave_n4.py build/tb_divider_top_N4/tb_divider_top.vcd out.png
"""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

VCD, OUT = sys.argv[1], sys.argv[2]
T_END = 165_000          # ps (Verilator VCD uses the 1 ps precision)
WANT = {  # display name -> (scope suffix, signal name)
    "clk": ("tb_divider_top", "clk"), "rst": ("tb_divider_top", "rst"),
    "start": ("tb_divider_top", "start"),
    "dividend": ("tb_divider_top", "dividend"), "divisor": ("tb_divider_top", "divisor"),
    "state": ("u_control_fsm", "state"), "cnt": ("u_control_fsm", "cnt"),
    "busy": ("tb_divider_top", "busy"), "done": ("tb_divider_top", "done"),
    "div_by_zero": ("tb_divider_top", "div_by_zero"),
    "quotient": ("tb_divider_top", "quotient"), "remainder": ("tb_divider_top", "remainder"),
}
ORDER = list(WANT)
STATE = {0: "IDLE", 1: "RUN", 2: "DONE", 3: "RESTORE"}

ids, scope, t, data = {}, [], 0, {k: [] for k in WANT}
with open(VCD) as f:
    for line in f:
        tok = line.split()
        if not tok:
            continue
        if tok[0] == "$scope":
            scope.append(tok[2])
        elif tok[0] == "$upscope":
            scope.pop()
        elif tok[0] == "$var":
            code, name = tok[3], tok[4]
            for k, (sc, sig) in WANT.items():
                if name == sig and scope and scope[-1] == sc and k not in ids.values():
                    ids.setdefault(code, k)
        elif line[0] == "#":
            t = int(line[1:])
            if t > T_END:
                break
        elif line[0] == "b":
            val, code = tok[0][1:], tok[1]
            if code in ids:
                data[ids[code]].append((t, int(val.replace("x", "0").replace("z", "0"), 2)))
        elif line[0] in "01xz":
            code = line[1:].strip()
            if code in ids:
                data[ids[code]].append((t, 1 if line[0] == "1" else 0))

fig, ax = plt.subplots(figsize=(15, 7.5))
H = 0.6
for row, name in enumerate(ORDER):
    y0 = (len(ORDER) - 1 - row) * 1.0
    ev = data[name] + [(T_END, None)]
    ax.text(-1500, y0 + H / 2, name, ha="right", va="center", family="monospace", fontsize=10)
    one_bit = name in ("clk", "rst", "start", "busy", "done", "div_by_zero")
    for (ta, va), (tb, _) in zip(ev, ev[1:]):
        if tb <= ta:
            continue
        if one_bit:
            yy = y0 + (H if va else 0)
            ax.plot([ta, tb], [yy, yy], color="#1f4e79", lw=1.6)
            ax.plot([tb, tb], [y0, y0 + H], color="#1f4e79", lw=0.6, alpha=0.3)
        else:
            ax.add_patch(plt.Rectangle((ta + 300, y0), tb - ta - 600, H, fc="#e8f0fa", ec="#1f4e79", lw=1))
            label = STATE.get(va, str(va)) if name == "state" else str(va)
            if tb - ta > 4000:
                ax.text((ta + tb) / 2, y0 + H / 2, label, ha="center", va="center", fontsize=8)
for c in range(0, T_END, 10_000):
    ax.axvline(c + 5_000, color="grey", lw=0.4, alpha=0.4)   # rising edges
ax.set_xlim(-14_000, T_END)
ax.set_ylim(-0.5, len(ORDER))
ax.set_yticks([])
ax.set_xlabel("time (ns)")
ax.set_xticks(range(0, T_END + 1, 20_000), [str(x // 1000) for x in range(0, T_END + 1, 20_000)])
ax.set_title("tb_divider_top, N = 4: 7 / 2 = 3 r 1 (8 busy cycles, 3 RESTORE), then 5 / 0  (compare with Fig. 10)")
for s in ("top", "right", "left"):
    ax.spines[s].set_visible(False)
plt.tight_layout()
plt.savefig(OUT, dpi=130)
print("wrote", OUT)
