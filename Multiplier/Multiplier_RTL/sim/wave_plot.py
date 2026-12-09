#!/usr/bin/env python3
"""Draw the waveform figures of the multiplier verification document.

Usage (called by sim/gen_waveforms.sh):
  python3 sim/wave_plot.py build_waves docs/waves

Steps 4 and 5 of the flow:
  4. read each VCD (vcd.py): header ($var) -> signal codes, then the list of
     times (#t, in ps) with the values that changed; keep only the signals of
     each figure and the changes inside its time window
  5. draw 1-bit signals as high/low lines and buses as boxes with their value;
     grey vertical lines = rising clock edges; rows whose label ends in
     "(modelo)" are the testbench reference model (drawn in a second colour)
"""
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vcd import read_vcd  # noqa: E402

VCD_DIR, OUT_DIR = sys.argv[1], sys.argv[2]
os.makedirs(OUT_DIR, exist_ok=True)

INK, FILL = "#1f4e79", "#e8f0fa"          # module signals
EXP_INK, EXP_FILL = "#7a4b00", "#fbf0dc"  # reference model rows
STATE = {0: "IDLE", 1: "LOAD", 2: "RUN", 3: "DONE"}

# ---------------------------------------------------------------- formatters
dec = str
def hex64(v):  return f"{v >> 32:08X}\n{v & 0xFFFFFFFF:08X}"
def hex32(v):  return f"{v:08X}"
def bin8(v):   return f"{(v >> 4) & 0xF:04b}_{v & 0xF:04b}"
def bin4(v):   return f"{v & 0xF:04b}"
def state(v):  return STATE.get(v, str(v))
def dec_or_hex(v):
    return str(v) if v < 1_000_000 else hex64(v)
def pow2(v):
    return f"2^{v.bit_length() - 1}" if v > 0 and v & (v - 1) == 0 else str(v)


_cache = {}
def vcd(name):
    if name not in _cache:
        _cache[name] = read_vcd(os.path.join(VCD_DIR, name + ".vcd"))
    return _cache[name]


def plot(fname, vcdname, title, t0_ns, t1_ns, rows, width=16, clk="clk"):
    """rows: (label, signal, fmt) ; fmt None -> 1-bit line."""
    data = vcd(vcdname)
    t0, t1 = t0_ns * 1000, t1_ns * 1000
    span = t1 - t0
    n = len(rows)
    row_h = 0.5 if all(f is not hex64 for _, _, f in rows) else 0.62
    fig, ax = plt.subplots(figsize=(width, row_h * n + 1.0))
    H = 0.62
    plot_w_pt = width * 0.84 * 72
    for r, (label, sig, fmt) in enumerate(rows):
        is_exp = label.endswith("(modelo)")
        ink, fill = (EXP_INK, EXP_FILL) if is_exp else (INK, FILL)
        y0 = (n - 1 - r) * 1.0
        ev = data[sig]
        # value at t0 plus every change inside the window
        before = [e for e in ev if e[0] <= t0]
        seg = ([(t0, before[-1][1])] if before else []) + [e for e in ev if t0 < e[0] < t1]
        # collapse several changes at the same time (keep the last)
        clean = []
        for ta, va in seg:
            if clean and clean[-1][0] == ta:
                clean[-1] = (ta, va)
            else:
                clean.append((ta, va))
        clean.append((t1, None))
        ax.text(t0 - span * 0.01, y0 + H / 2, label, ha="right", va="center",
                family="monospace", fontsize=8.5, color=ink)
        prev = None
        for (ta, va), (tb, _) in zip(clean, clean[1:]):
            if tb <= ta:
                continue
            if fmt is None:
                yy = y0 + (H if va else 0)
                if prev is not None and prev != va:
                    ax.plot([ta, ta], [y0, y0 + H], color=ink, lw=1.3)
                ax.plot([ta, tb], [yy, yy], color=ink, lw=1.3)
                prev = va
            else:
                pad = span * 0.0015
                ax.add_patch(plt.Polygon(
                    [(ta + pad, y0 + H / 2), (ta + 2 * pad, y0), (tb - 2 * pad, y0),
                     (tb - pad, y0 + H / 2), (tb - 2 * pad, y0 + H), (ta + 2 * pad, y0 + H)],
                    closed=True, fc=fill, ec=ink, lw=0.9))
                text = fmt(va)
                lines = text.split("\n")
                fs = 7.5 if len(lines) == 1 else 6.8
                need = max(len(s) for s in lines) * fs * 0.62 + 4
                if (tb - ta) / span * plot_w_pt > need:
                    ax.text((ta + tb) / 2, y0 + H / 2, text, ha="center", va="center",
                            fontsize=fs, family="monospace", color="#111111",
                            linespacing=1.0)
    # rising clock edges
    if clk and clk in data:
        for (ta, va) in data[clk]:
            if va == 1 and t0 <= ta <= t1:
                ax.axvline(ta, color="grey", lw=0.5, alpha=0.35, zorder=0)
    elif not clk:          # combinational testbench: one line per test vector (1 ns)
        for ta in range(t0, t1 + 1, 1000):
            ax.axvline(ta, color="grey", lw=0.5, alpha=0.35, zorder=0)
    ax.set_xlim(t0 - span * 0.17, t1)
    ax.set_ylim(-0.4, n)
    ax.set_yticks([])
    # ticks in ns, about 10 per figure
    raw = span / 1000 / 10
    step = next(s for s in (1, 2, 5, 10, 20, 25, 50, 100, 200, 500, 1000, 2000) if s >= raw)
    first = -(-t0_ns // step) * step
    ticks = list(range(int(first), int(t1_ns) + 1, step))
    ax.set_xticks([t * 1000 for t in ticks], [f"{t:,}".replace(",", " ") for t in ticks],
                  fontsize=7.5)
    ax.set_xlabel("tiempo (ns)", fontsize=8)
    ax.set_title(title, fontsize=8.5, loc="left")
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    plt.tight_layout()
    out = os.path.join(OUT_DIR, fname)
    plt.savefig(out, dpi=150)
    plt.close(fig)
    print("wrote", out)


# =============================================================== Level 2: ALU
A = "tb_chk_ALU."
plot("fig01_alu.png", "tb_chk_ALU",
     "tb_chk_ALU: sumas de la Fig. 3.6 (0-4 ns), casos límite (4-11 ns); un caso por ns",
     0, 11, [("OP", A + "OP", None), ("A", A + "A", hex64), ("B", A + "B", hex64),
             ("Y", A + "Y", hex64), ("exp_Y (modelo)", A + "exp_Y", hex64)],
     width=17, clk=None)

# =========================================================== Level 2: Contador
C = "tb_chk_Contador."
cnt_rows = [("clk", C + "clk", None), ("reset", C + "reset", None),
            ("start", C + "start", None), ("pause", C + "pause", None),
            ("Q", C + "Q", dec), ("exp_Q (modelo)", C + "exp_Q", dec),
            ("finished", C + "finished", None),
            ("exp_finished (modelo)", C + "exp_finished", None)]
plot("fig02_contador_cuenta.png", "tb_chk_Contador",
     "tb_chk_Contador: cuenta de 0 a 31, saturación en 31 y reset asíncrono",
     0, 400, cnt_rows, width=18)
plot("fig03_contador_pause.png", "tb_chk_Contador",
     "tb_chk_Contador: start / pause / retención y reset asíncrono entre flancos",
     375, 525, cnt_rows, width=16)

# ==================================================== Level 2: Reg_Multiplicand
M = "tb_chk_Reg_Multiplicand."
plot("fig04_mcand_fig36.png", "tb_chk_Reg_Multiplicand",
     "tb_chk_Reg_Multiplicand: columna Multiplicand de la Fig. 3.6 (carga 2 y 4 desplazamientos)",
     0, 80, [("clk", M + "clk", None), ("reset", M + "reset", None),
             ("load", M + "load", None), ("shift_l", M + "shift_l", None),
             ("D[7:0]", M + "D", bin8), ("Q[7:0]", M + "Q", bin8),
             ("exp_Q[7:0] (modelo)", M + "exp_Q", bin8)], width=15)
plot("fig05_mcand_32shifts.png", "tb_chk_Reg_Multiplicand",
     "tb_chk_Reg_Multiplicand: últimos desplazamientos de DEADBEEF (llega a la mitad alta) y load con prioridad",
     335, 445, [("clk", M + "clk", None), ("load", M + "load", None),
                ("shift_l", M + "shift_l", None), ("D", M + "D", hex64),
                ("Q", M + "Q", hex64), ("exp_Q (modelo)", M + "exp_Q", hex64)], width=16)

# ===================================================== Level 2: Reg_Multiplier
P = "tb_chk_Reg_Multiplier."
plot("fig06_mplier_fig36.png", "tb_chk_Reg_Multiplier",
     "tb_chk_Reg_Multiplier: columna Multiplier de la Fig. 3.6 (carga 3 y 4 desplazamientos)",
     0, 80, [("clk", P + "clk", None), ("reset", P + "reset", None),
             ("load", P + "load", None), ("shift_r", P + "shift_r", None),
             ("D[3:0]", P + "D", bin4), ("Q[3:0]", P + "Q", bin4),
             ("exp_Q[3:0] (modelo)", P + "exp_Q", bin4),
             ("bit_bajo (Multiplier0)", P + "bit_bajo", None),
             ("exp_bit0 (modelo)", P + "exp_bit0", None)], width=15)
plot("fig07_mplier_32shifts.png", "tb_chk_Reg_Multiplier",
     "tb_chk_Reg_Multiplier: últimos desplazamientos de FFFFFFFF (queda en 0) y load con prioridad",
     335, 445, [("clk", P + "clk", None), ("load", P + "load", None),
               ("shift_r", P + "shift_r", None), ("D", P + "D", hex32),
               ("Q", P + "Q", hex32), ("exp_Q (modelo)", P + "exp_Q", hex32),
               ("bit_bajo", P + "bit_bajo", None)], width=16)

# ======================================================= Level 2: Reg_Product
R = "tb_chk_Reg_Product."
plot("fig08_product.png", "tb_chk_Reg_Product",
     "tb_chk_Reg_Product: columna Product de la Fig. 3.6 (D = salida de la ALU) y retención con write_prod = 0",
     0, 115, [("clk", R + "clk", None), ("reset", R + "reset", None),
              ("write_prod", R + "write_prod", None), ("D", R + "D", dec_or_hex),
              ("Q", R + "Q", dec_or_hex), ("exp_Q (modelo)", R + "exp_Q", dec_or_hex)],
     width=16)

# ======================================================= Level 1: tb_mult_top
T, U = "tb_mult_top.", "uut."
top_zoom = [("clk", T + "clk", None), ("reset", T + "reset", None),
            ("start", T + "start", None),
            ("multiplicand_in", T + "multiplicand_in", dec),
            ("multiplier_in", T + "multiplier_in", dec),
            ("state", U + "state", state), ("counter_q", U + "counter_q", dec),
            ("Multiplier0 (bit_bajo)", U + "bit_bajo", None),
            ("write_prod", U + "write_prod", None), ("shift_en", U + "shift_en", None),
            ("Multiplicand[7:0]", U + "multiplicand_q", bin8),
            ("Multiplier[3:0]", U + "multiplier_q", bin4),
            ("ALU[7:0]", U + "alu_out", bin8),
            ("Product[7:0]", U + "product_q", bin8),
            ("Product[7:0] (modelo)", T + "e_prod", bin8),
            ("ready", T + "ready", None)]
plot("fig09_top_fig36.png", "tb_mult_top",
     "tb_mult_top T01: 2 x 3, reset, LOAD y primeras iteraciones (comparar con la Fig. 3.6)",
     0, 110, top_zoom, width=17)

top_full = [("clk", T + "clk", None), ("start", T + "start", None),
            ("state", U + "state", state), ("counter_q", U + "counter_q", dec),
            ("shift_en", U + "shift_en", None),
            ("Multiplicand reg", U + "multiplicand_q", pow2),
            ("Multiplier reg", U + "multiplier_q", dec),
            ("Product reg", U + "product_q", dec),
            ("product_out", T + "product_out", dec), ("ready", T + "ready", None)]
plot("fig10_top_full.png", "tb_mult_top",
     "tb_mult_top T01: 2 x 3 = 6, operación completa (LOAD + 32 iteraciones, ready 34 ciclos después de start)",
     0, 380, top_full, width=20)

top_ops = [("clk", T + "clk", None), ("reset", T + "reset", None),
           ("start", T + "start", None),
           ("multiplicand_in", T + "multiplicand_in", dec),
           ("multiplier_in", T + "multiplier_in", dec),
           ("state", U + "state", state), ("counter_q", U + "counter_q", dec),
           ("product_out", T + "product_out", dec), ("ready", T + "ready", None)]
plot("fig11_top_b2b.png", "tb_mult_top",
     "tb_mult_top T04-T05: 123456 x 654321 y 7 x 9 seguidas; el resultado se mantiene en DONE",
     26_255, 27_180, top_ops, width=20)
plot("fig12_top_reset.png", "tb_mult_top",
     "tb_mult_top T06: reset a mitad de 1000 x 1000 y nueva operación 1000 x 3000",
     27_170, 27_700, top_ops, width=20)
plot("fig13_top_busy.png", "tb_mult_top",
     "tb_mult_top T07: un start con 99 x 99 mientras está ocupado se ignora (11 x 13 = 143)",
     27_675, 28_050, top_ops, width=18)
plot("fig14_top_p1.png", "tb_mult_top",
     "tb_mult_top P1 (nota, fuera del protocolo): los operandos cambian un ciclo después de start",
     28_030, 28_400, top_ops, width=18)
