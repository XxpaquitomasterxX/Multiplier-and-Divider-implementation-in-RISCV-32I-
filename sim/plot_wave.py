#!/usr/bin/env python3
"""Render T01 of tb_mult_top (2 x 3, Patterson Fig. 3.6) from its VCD as PNGs.

  zoom : reset, start, LOAD and the first iterations, registers in binary
         (low bits) for side-by-side comparison with the Fig. 3.6 table
  full : the whole operation (32 iterations) until ready, values in decimal

Usage (after `bash sim/run_verilator.sh --vcd`):
  python3 sim/plot_wave.py build/tb_mult_top_wave/tb_mult_top.vcd docs/
"""
import os
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

VCD, OUTDIR = sys.argv[1], sys.argv[2]
TB, DUT = "tb_mult_top", "uut"
WANT = {  # display name -> (scope, signal)
    "clk": (TB, "clk"), "reset": (TB, "reset"), "start": (TB, "start"),
    "multiplicand_in": (TB, "multiplicand_in"), "multiplier_in": (TB, "multiplier_in"),
    "state": (DUT, "state"), "counter_q": (DUT, "counter_q"),
    "Multiplier0 (bit_bajo)": (DUT, "bit_bajo"), "write_prod": (DUT, "write_prod"),
    "shift_en": (DUT, "shift_en"),
    "Multiplicand reg": (DUT, "multiplicand_q"), "Multiplier reg": (DUT, "multiplier_q"),
    "Product reg": (DUT, "product_q"), "ready": (TB, "ready"),
}
ONE_BIT = {"clk", "reset", "start", "Multiplier0 (bit_bajo)", "write_prod", "shift_en", "ready"}
STATE = {0: "IDLE", 1: "LOAD", 2: "RUN", 3: "DONE"}
T_MAX = 420_000  # ps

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
            if t > T_MAX:
                break
        elif line[0] == "b":
            val, code = tok[0][1:], tok[1]
            if code in ids:
                data[ids[code]].append((t, int(val.replace("x", "0").replace("z", "0"), 2)))
        elif line[0] in "01xz":
            code = line[1:].strip()
            if code in ids:
                data[ids[code]].append((t, 1 if line[0] == "1" else 0))


def plot(names, t0, t1, fmt, title, out, width):
    fig, ax = plt.subplots(figsize=(width, 0.62 * len(names) + 1.2))
    H = 0.6
    span = t1 - t0
    for row, name in enumerate(names):
        y0 = (len(names) - 1 - row) * 1.0
        ev = [(max(a, t0), v) for a, v in data[name] if a < t1]
        # keep only the last value before t0
        ev = [e for i, e in enumerate(ev) if i == len(ev) - 1 or ev[i + 1][0] > t0]
        ev = ev + [(t1, None)]
        ax.text(t0 - span * 0.008, y0 + H / 2, fmt.get(name, (name,))[0], ha="right",
                va="center", family="monospace", fontsize=9)
        for (ta, va), (tb, _) in zip(ev, ev[1:]):
            if tb <= ta:
                continue
            if name in ONE_BIT:
                yy = y0 + (H if va else 0)
                ax.plot([ta, tb], [yy, yy], color="#1f4e79", lw=1.6)
                ax.plot([tb, tb], [y0, y0 + H], color="#1f4e79", lw=0.6, alpha=0.3)
            else:
                pad = span * 0.0012
                ax.add_patch(plt.Rectangle((ta + pad, y0), tb - ta - 2 * pad, H,
                                           fc="#e8f0fa", ec="#1f4e79", lw=1))
                if name == "state":
                    label = STATE.get(va, str(va))
                else:
                    label = fmt.get(name, (name, str))[1](va)
                if (tb - ta) / span * width * 72 > 6.2 * len(label):   # fits?
                    ax.text((ta + tb) / 2, y0 + H / 2, label, ha="center", va="center",
                            fontsize=8, family="monospace")
    for c in range(5_000, t1, 10_000):          # rising edges
        if c >= t0:
            ax.axvline(c, color="grey", lw=0.4, alpha=0.4)
    ax.set_xlim(t0 - span * 0.2, t1)
    ax.set_ylim(-0.5, len(names))
    ax.set_yticks([])
    step = 10_000 if span <= 150_000 else 40_000
    ticks = [x for x in range(0, t1 + 1, step) if x >= t0]
    ax.set_xticks(ticks, [str(x // 1000) for x in ticks])
    ax.set_xlabel("time (ns)")
    ax.set_title(title)
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    plt.tight_layout()
    plt.savefig(out, dpi=130)
    plt.close(fig)
    print("wrote", out)


dec = lambda v: str(v)
names_all = list(WANT)

# 1) Zoom: compare with the Fig. 3.6 table (4-bit example of the book)
zoom_fmt = {
    "Multiplicand reg": ("Multiplicand[7:0]", lambda v: format(v & 0xFF, "08b")),
    "Multiplier reg": ("Multiplier[3:0]", lambda v: format(v & 0xF, "04b")),
    "Product reg": ("Product[7:0]", lambda v: format(v & 0xFF, "08b")),
}
plot(names_all, 0, 110_000, zoom_fmt,
     "tb_mult_top T01: 2 x 3 (compare with Fig. 3.6) - LOAD, then iterations 1..6",
     os.path.join(OUTDIR, "wave_2x3_fig3_6.png"), 16)

# 2) Full operation: 32 iterations until ready
pow2 = lambda v: f"2^{v.bit_length() - 1}" if v > 0 and v & (v - 1) == 0 else str(v)
full_fmt = {k: (k, dec) for k in ("Multiplier reg", "Product reg",
                                  "multiplicand_in", "multiplier_in", "counter_q")}
full_fmt["Multiplicand reg"] = ("Multiplicand reg", pow2)   # 2 x 2^i: shown as a power of 2
plot(names_all, 0, 400_000, full_fmt,
     "tb_mult_top T01: 2 x 3 = 6, full operation (LOAD + 32 iterations, ready 34 cycles after start)",
     os.path.join(OUTDIR, "wave_2x3_full.png"), 22)
