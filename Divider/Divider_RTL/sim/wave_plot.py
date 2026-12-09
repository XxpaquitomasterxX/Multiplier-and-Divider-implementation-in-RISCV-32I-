#!/usr/bin/env python3
"""wave_plot.py - lee los VCD de gen_waveforms.sh y dibuja las 11 figuras.
Uso: python3 sim/wave_plot.py <dir con los .vcd> <dir de salida>

Funcionamiento:
  read_vcd() recorre el VCD una vez. De la cabecera ($scope/$var) arma un mapa
  codigo -> ruta jerarquica (p. ej. "tb_alu.sy"). Luego, en la seccion de
  valores, guarda cada cambio (#tiempo, valor) solo de las senales pedidas y
  solo dentro de la ventana [t0, t1]; ademas agrega el valor vigente en t0.
  render() dibuja cada senal: las de 1 bit como linea alto/bajo y los buses
  como cajas con el valor (bin, hex, dec o nombre de estado). Las lineas grises
  son los flancos de subida del reloj (periodo 10 ns, primer flanco en 5 ns).
"""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

STATE = {0: "IDLE", 1: "RUN", 2: "DONE", 3: "RESTORE"}
BLUE = "#1f4e79"


def read_vcd(path, want, t0, t1):
    """want: list of dotted paths relative to the tb top (e.g. 'tb_alu.dut_s.y').
    Returns {path: [(t, int_or_None)]} with the value in force at t0 first."""
    code2paths, scope = {}, []
    cur, out = {}, {p: [] for p in want}
    t = 0
    started = False
    with open(path) as f:
        for line in f:
            if not started:
                tok = line.split()
                if not tok:
                    continue
                if tok[0] == "$scope":
                    scope.append(tok[2])
                elif tok[0] == "$upscope":
                    scope.pop()
                elif tok[0] == "$var":
                    code, name = tok[3], tok[4]
                    full = ".".join(scope[1:] + [name])   # drop TOP
                    if full in out:
                        code2paths.setdefault(code, []).append(full)
                elif tok[0] == "$enddefinitions":
                    started = True
                continue
            c = line[0]
            if c == "#":
                nt = int(line[1:])
                if t < t0 <= nt:
                    for p in want:
                        out[p].append((t0, cur.get(p)))
                t = nt
                if t > t1:
                    break
            elif c == "b":
                val, code = line[1:].split()
                if code in code2paths:
                    v = None if any(ch in val for ch in "xXzZ") else int(val, 2)
                    for p in code2paths[code]:
                        cur[p] = v
                        if t0 <= t <= t1:
                            out[p].append((t, v))
            elif c in "01xXzZ":
                code = line[1:].strip()
                if code in code2paths:
                    v = None if c in "xXzZ" else int(c)
                    for p in code2paths[code]:
                        cur[p] = v
                        if t0 <= t <= t1:
                            out[p].append((t, v))
    missing = [p for p in want if p not in sum(code2paths.values(), [])]
    if missing:
        raise SystemExit(f"signals not found: {missing}")
    for p in want:
        if not out[p] or out[p][0][0] > t0:
            out[p].insert(0, (t0, cur.get(p)))
    return out


def fmt_val(v, fmt, width):
    if v is None:
        return "X"
    if fmt == "dec":
        return str(v)
    if fmt == "bin":
        s = format(v, f"0{width}b")
        return "_".join(s[i:i + 4] for i in range(0, len(s), 4)) if width > 4 else s
    if fmt == "hex":
        s = format(v, f"0{(width + 3) // 4}x")
        if len(s) > 8:
            return s[:-8] + "\n" + s[-8:]
        return s
    if fmt == "state":
        return STATE.get(v, str(v))
    return str(v)


def render(vcd, sigs, t0_ns, t1_ns, out, title, grid_ns=10.0, grid_off_ns=5.0,
           width_in=15.0, fs=8, highlight=None):
    """sigs: list of (label, path, fmt, width). fmt 'bit' for 1-bit lines.
    highlight: list of (t_from_ns, t_to_ns, text) shaded spans."""
    t0, t1 = int(t0_ns * 1000), int(t1_ns * 1000)
    data = read_vcd(vcd, [s[1] for s in sigs], t0, t1)
    n = len(sigs)
    fig, ax = plt.subplots(figsize=(width_in, 0.55 * n + 1.3))
    H = 0.62
    span = t1 - t0
    for row, (label, path, fmt, width) in enumerate(sigs):
        y0 = (n - 1 - row) * 1.0
        ev = data[path] + [(t1, None)]
        ax.text(t0 - span * 0.01, y0 + H / 2, label, ha="right", va="center",
                family="monospace", fontsize=fs + 1)
        if fmt == "bit":
            pts_x, pts_y = [], []
            for (ta, va), (tb, _) in zip(ev, ev[1:]):
                if tb < ta:
                    continue
                yy = y0 + (H if va else 0)
                pts_x += [ta, tb]
                pts_y += [yy, yy]
            ax.plot(pts_x, pts_y, color=BLUE, lw=1.5)
        else:
            for (ta, va), (tb, _) in zip(ev, ev[1:]):
                if tb <= ta:
                    continue
                inset = min(span * 0.002, (tb - ta) * 0.15)
                ax.add_patch(plt.Rectangle((ta + inset, y0), tb - ta - 2 * inset, H,
                                           fc="#fde8e8" if va is None else "#e8f0fa",
                                           ec=BLUE, lw=0.9))
                txt = fmt_val(va, fmt, width)
                longest = max(len(x) for x in txt.split("\n"))
                # width available in characters (approx.)
                avail = (tb - ta) / span * width_in * 72 / (fs * 0.62)
                if longest <= avail:
                    ax.text((ta + tb) / 2, y0 + H / 2, txt, ha="center", va="center",
                            fontsize=fs if "\n" not in txt else fs - 1, family="monospace",
                            linespacing=0.95)
    if grid_ns:
        g = int(grid_ns * 1000)
        k0 = (t0 - int(grid_off_ns * 1000)) // g + 1
        x = k0 * g + int(grid_off_ns * 1000)
        while x <= t1:
            ax.axvline(x, color="grey", lw=0.5, alpha=0.45, zorder=0)
            x += g
    if highlight:
        for a, b, txt in highlight:
            ax.axvspan(a * 1000, b * 1000, color="#f6d55c", alpha=0.18, zorder=0)
            ax.text((a + b) * 500, n - 0.2, txt, ha="center", va="bottom", fontsize=fs)
    ax.set_xlim(t0 - span * 0.13, t1)
    ax.set_ylim(-0.4, n + (0.5 if highlight else 0.1))
    ax.set_yticks([])
    # ticks in ns
    import numpy as np
    step = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000][
        int(np.searchsorted([1, 2, 5, 10, 20, 50, 100, 200, 500, 1000], span / 1000 / 10))
        if span / 1000 / 10 <= 1000 else -1]
    first = int(np.ceil(t0_ns / step) * step)
    ticks = list(range(first, int(t1_ns) + 1, step))
    ax.set_xticks([x * 1000 for x in ticks], [f"{x:,}".replace(",", " ") for x in ticks], fontsize=fs)
    ax.set_xlabel("tiempo (ns)", fontsize=fs + 1)
    ax.set_title(title, fontsize=fs + 3, loc="left")
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    plt.tight_layout()
    plt.savefig(out, dpi=140)
    plt.close(fig)
    print("wrote", out)

if __name__ == "__main__":
    VCD, OUT = sys.argv[1], sys.argv[2]
    import os
    os.makedirs(OUT, exist_ok=True)
    B="bit"
    L="tb_leaf_cells."
    render(f"{VCD}/leaf.vcd",[("fa_a",L+"fa_a",B,1),("fa_b",L+"fa_b",B,1),("fa_cin",L+"fa_cin",B,1),("fa_s",L+"fa_s",B,1),("fa_cout",L+"fa_cout",B,1),
     ("mx_sel",L+"mx_sel",B,1),("mx_d0",L+"mx_d0",B,1),("mx_d1",L+"mx_d1",B,1),("mx_y",L+"mx_y",B,1)],
     0,16,f"{OUT}/01_leaf_comb.png","tb_leaf_cells: full_adder (0-8 ns) y mux2_bit (8-16 ns), las 8 combinaciones de cada uno",grid_ns=1,grid_off_ns=0,width_in=13)
    render(f"{VCD}/leaf.vcd",[("clk",L+"clk",B,1),("ff_rst",L+"ff_rst",B,1),("ff_en",L+"ff_en",B,1),("ff_d",L+"ff_d",B,1),("ff_q",L+"ff_q",B,1),("ff_exp (modelo)",L+"ff_exp",B,1)],
     20,240,f"{OUT}/02_leaf_dff.png","tb_leaf_cells: dff_en con rst/en/d aleatorios; ff_q sigue a ff_exp en cada flanco",width_in=13)
    Bk="tb_blocks."
    render(f"{VCD}/blocks.vcd",[("a",Bk+"s_a","bin",4),("b",Bk+"s_b","bin",4),("sel",Bk+"s_sel",B,1),("inv",Bk+"s_inv",B,1),("cin",Bk+"s_cin",B,1),("s_in",Bk+"s_sin",B,1),
     ("mux2 y",Bk+"mux_y","bin",4),("shr1 y",Bk+"shr_y","bin",4),("shl1 y",Bk+"shl_y","bin",4),("cond_inv y",Bk+"inv_y","bin",4),("adder s",Bk+"add_s","bin",4),("adder cout",Bk+"add_co",B,1),("eq_cmp eq",Bk+"eq_y",B,1),("zero_detect z",Bk+"z_y",B,1)],
     332,348,f"{OUT}/03_blocks_comb.png","tb_blocks: bloques combinacionales W=4 con a = 0101 y b = 0011..0110 (barrido exhaustivo)",grid_ns=1,grid_off_ns=0,width_in=15)
    render(f"{VCD}/blocks.vcd",[("clk",Bk+"clk",B,1),("rst",Bk+"c_rst",B,1),("clr",Bk+"c_clr",B,1),("en",Bk+"c_en",B,1),("counter q",Bk+"c_q","dec",3),("q esperado (modelo)",Bk+"c_exp","dec",3)],
     21280,21560,f"{OUT}/04_blocks_counter.png","tb_blocks: counter W=3: cuenta con en, se borra con clr y da la vuelta de 7 a 0",width_in=15)
    D="tb_divisor_reg."
    render(f"{VCD}/divreg.vcd",[("clk",D+"clk",B,1),("rst",D+"t_rst",B,1),("load",D+"t_load",B,1),("shift_en",D+"t_shift",B,1),("q (W=8)",D+"t_q","bin",8)],
     50030,50130,f"{OUT}/05_divisor_reg.png","tb_divisor_reg: columna Divisor de la traza 7 / 2 (N=4): carga 0010_0000 y desplaza a la derecha",width_in=13)
    R="tb_remainder_reg."
    render(f"{VCD}/remreg.vcd",[("clk",R+"clk",B,1),("rst",R+"rst",B,1),("load",R+"load",B,1),("we",R+"we",B,1),("load_val",R+"load_val","hex",64),("wr_data",R+"wr_data","hex",64),("q",R+"q","hex",64),("q esperado (modelo)",R+"exp_q","hex",64)],
     15,135,f"{OUT}/06_remainder_reg.png","tb_remainder_reg (W=64): primeros ciclos aleatorios; q coincide con el modelo en cada flanco",width_in=18,fs=7)
    Q="tb_quotient_reg."
    render(f"{VCD}/quoreg.vcd",[("clk",Q+"clk",B,1),("load",Q+"t_load",B,1),("shift_en",Q+"t_shift",B,1),("bit_in",Q+"t_bit",B,1),("q (W=4)",Q+"t_q","bin",4)],
     50030,50110,f"{OUT}/07_quotient_reg.png","tb_quotient_reg: bits del cociente de 7 / 2 (0,0,0,1,1) entran por la derecha -> 0011",width_in=13)
    A="tb_alu."
    render(f"{VCD}/alu.vcd",[("a",A+"sa","dec",8),("b",A+"sb","dec",8),("sub",A+"ssub",B,1),("y",A+"sy","dec",8),("cout",A+"sco",B,1)],
     51212,51218,f"{OUT}/08_alu_exh.png","tb_alu (W=8, exhaustivo): a = 100, b = 6..8; sub=0 suma, sub=1 resta",grid_ns=1,grid_off_ns=0,width_in=13)
    render(f"{VCD}/alu.vcd",[("a",A+"sa","bin",8),("b",A+"sb","bin",8),("sub",A+"ssub",B,1),("y",A+"sy","bin",8),("cout",A+"sco",B,1)],
     181072,181075,f"{OUT}/09_alu_trace.png","tb_alu: columna ALU de la traza 7 / 2: resta, restauración y resta positiva",grid_ns=1,grid_off_ns=0,width_in=13)
    F="tb_control_fsm."
    render(f"{VCD}/fsm.vcd",[("clk",F+"clk",B,1),("rst",F+"rst",B,1),("start",F+"start",B,1),("divisor",F+"divisor","dec",4),("neg",F+"neg",B,1),
     ("state",F+"dut.state","state",2),("state (modelo)",F+"m_state","state",2),("cnt",F+"dut.cnt","dec",3),
     ("load",F+"load",B,1),("iter_en",F+"iter_en",B,1),("rem_we",F+"rem_we",B,1),("alu_sub",F+"alu_sub",B,1),("q_bit",F+"q_bit",B,1),
     ("busy",F+"busy",B,1),("done",F+"done",B,1),("div_by_zero",F+"div_by_zero",B,1)],
     1260,1400,f"{OUT}/10_control_fsm.png","tb_control_fsm (N=4): una operación completa IDLE/DONE -> RUN ... RESTORE ... -> DONE (neg aleatorio)",width_in=15)
    T="tb_divider_top."
    render(f"{VCD}/top.vcd",[("clk",T+"clk",B,1),("rst",T+"rst",B,1),("start",T+"start",B,1),("dividend",T+"dividend","dec",4),("divisor",T+"divisor","dec",4),
     ("state",T+"dut.u_control_fsm.state","state",2),("cnt",T+"dut.u_control_fsm.cnt","dec",3),("busy",T+"busy",B,1),("done",T+"done",B,1),("div_by_zero",T+"div_by_zero",B,1),
     ("quo_q",T+"dut.quo_q","bin",4),("div_q",T+"dut.div_q","bin",8),("rem_q",T+"dut.rem_q","bin",8),("quotient",T+"quotient","dec",4),("remainder",T+"remainder","dec",4)],
     0,165,f"{OUT}/11_divider_top.png","tb_divider_top (N=4): 7 / 2 = 3 residuo 1 en 8 ciclos de busy (3 RESTORE), luego 5 / 0 (comparar con la Fig. 10)",width_in=16)
