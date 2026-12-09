# 32-bit Sequential Multiplier: SystemVerilog RTL

Proyecto Corto 2 (multiplier). Implementation of the **first version** of the multiplication hardware in Patterson & Hennessy, *COD RISC-V 2nd ed.*, Ch. 3, Figs. 3.3, 3.4 and 3.6. The architecture is described in `../Documentation/Multiplier_Architecture_Document.docx`.

- Fig. 3.3: 64-bit Multiplicand (shifts left), 32-bit Multiplier (shifts right), 64-bit ALU, 64-bit Product, and control.
- Fig. 3.4: the algorithm (test Multiplier0 → add → shift → repeat 32 times).
- Fig. 3.6: the 2 × 3 example used as the cycle-by-cycle reference.

The RTL was written by the multiplier's author and was left unchanged during verification. The self-checking testbenches, the scripts and the waveform flow were added afterwards.

## 1. Structure

```
rtl/           ALU, Contador, Reg_Multiplicand, Reg_Multiplier, Reg_Product   (blocks of Fig. 3.3)
               main                                                            (top: datapath + control FSM)
tb/            tb_mult_top.sv     self-checking top-level testbench
               tb_main.sv         original top testbench (checks 5 products)
               tb_ALU, tb_Contador, tb_Reg_Multiplicand, tb_Reg_Multiplier, tb_Reg_Product
                                  original stimulus-only testbenches (for viewing waveforms)
tb/unit/       tb_chk_ALU, tb_chk_Contador, tb_chk_Reg_Multiplicand,
               tb_chk_Reg_Multiplier, tb_chk_Reg_Product   (self-checking, one per module)
sim/           rtl_files.f (compile order), run_verilator.sh, run_xsim.sh, xsim_batch.tcl,
               xsim_gui.tcl, vivado_project.tcl, gen_waveforms.sh, wave_plot.py, vcd.py, plot_wave.py
```

One module per file; the file name is the module name. Every file has `` `timescale 1ns/1ps ``.

Generated output: `build/` (Verilator), `xsim_build/` (xsim), `vivado/` (Vivado project), `build_waves/` and `docs/waves/` (waveform figures). The figures already generated are in `../Documentation/waves/` (fig01 … fig14) and `../Documentation/wave_2x3_*.png`.

### Modules

| Module | Fig. 3.3 block | Behaviour |
|---|---|---|
| `ALU` | 64-bit ALU | `Y = A + B` (OP = 0) or `A − B` (OP = 1); `main` ties OP = 0 |
| `Reg_Multiplicand` | Multiplicand, "Shift left" | reset → 0; `load` → D; `shift_l` → Q << 1; else hold |
| `Reg_Multiplier` | Multiplier, "Shift right" | reset → 0; `load` → D; `shift_r` → Q >> 1; `bit_bajo` = Q[0] (Multiplier0) |
| `Reg_Product` | Product, "Write" | reset → 0; `write_prod` → D; else hold |
| `Contador` | "32nd repetition?" | 6-bit counter; counts while `start && !pause`, saturates at 31; `finished = (Q == 31)` |
| `main` | Control test + datapath | FSM `IDLE → LOAD → RUN → DONE`; one Fig. 3.4 iteration per clock cycle in RUN |

### Top-level interface

```systemverilog
module main (
  input  logic        clk,
  input  logic        reset,            // asynchronous, active-high
  input  logic        start,            // one-cycle pulse
  input  logic [31:0] multiplicand_in,
  input  logic [31:0] multiplier_in,
  output logic [63:0] product_out,
  output logic        ready             // high while in DONE (result valid)
);
```

## 2. How to simulate

All scripts move to this folder (`Multiplier_RTL/`) first, so they can be run from anywhere.

**Verilator ≥ 5.0.** `bash sim/run_verilator.sh [--vcd]`
- Runs the 5 unit testbenches, `tb_mult_top` and the 6 original testbenches, and ends with `REGRESSION: PASS` or `FAIL`.
- `--vcd` adds a short run of `tb_mult_top` (without the 10 000 random operations) that writes `build/tb_mult_top_wave/tb_mult_top.vcd`. Plot it with `python3 sim/plot_wave.py build/tb_mult_top_wave/tb_mult_top.vcd docs/`.

**Vivado xsim.** There are two options:
- GUI: in the Vivado Tcl console, run `source sim/vivado_project.tcl` and then *Run Behavioral Simulation*. The simulation top is `tb_mult_top`; to run another testbench, right-click it in *Simulation Sources* → *Set as Top*.
- Batch: with `settings64.sh` sourced, run `bash sim/run_xsim.sh` to run every testbench, or `bash sim/run_xsim.sh gui` to open the GUI with the Fig. 3.3 registers during 2 × 3 (Fig. 3.6). Every batch run logs all signals to `xsim_build/<tb>.wdb`.

**Waveform figures.** `bash sim/gen_waveforms.sh`
- Copies each self-checking testbench to `build_waves/` with a `$dumpfile/$dumpvars` added (the RTL and the original files are not modified), simulates it with Verilator `--trace`, and draws the 14 figures in `docs/waves/` with `sim/wave_plot.py` (VCD reader in `sim/vcd.py`).
- Each unit testbench starts with a deterministic section that reproduces its column of Fig. 3.6. The reference model signals are named `exp_*`, so they appear next to the module's output in the figures.

## 3. Independent verification

The self-checking testbenches were written from the assignment and the textbook, not from the RTL. Each expected value comes from:

| What is compared | Source |
|---|---|
| product | reference model `{32'b0, a} * {32'b0, b}` (unsigned, 64 bits) |
| every iteration, cycle by cycle | Fig. 3.4: 1. test Multiplier0 → 1a. Product += Multiplicand → 2. Multiplicand <<= 1 → 3. Multiplier >>= 1 |
| number of repetitions | exactly 32 per operation (Fig. 3.4, "32nd repetition?") |
| values after LOAD | Fig. 3.3 legend: multiplicand in the right half, Product = 0 |
| final register values | Multiplier = 0 and Multiplicand = a · 2³² after 32 shifts |
| 2 × 3 trace | Fig. 3.6 (iterations 0–4, extended to 32/64 bits) |
| modules | behaviour of each Fig. 3.3 block (shift registers, ALU, counter) |

**`tb_mult_top` tests:**

| Test | What it checks |
|---|---|
| T01 | Fig. 3.6: 2 × 3, register by register, iteration by iteration |
| T02 | corner cases: 0, maximum, 2³¹ × 2³¹, AAAA…/5555… patterns, maximum × 2ᵏ in both directions |
| T03 | 10 000 random operations, mixed with narrow operands |
| T04 | back-to-back operations (`start` the cycle after `ready` rises) |
| T05 | the result holds while waiting in DONE |
| T06 | reset in the middle of an operation |
| T07 | a `start` pulse while busy is ignored |
| scoreboard | on every iteration cycle, the three registers are compared against Fig. 3.4; on every LOAD, against the Fig. 3.3 initial values |

The only internal signals that are read are `multiplicand_q`, `multiplier_q`, `product_q` (the Fig. 3.3 registers) and `load_regs`, `shift_en` (to know when a load or an iteration happens), through the instance `uut`.

### Results (Verilator 5.020, 2026-12-09; previously repeated with Icarus Verilog 12)

| Testbench | Result |
|---|---|
| tb_chk_ALU | 6 011 checks, 0 errors |
| tb_chk_Contador | 2 055 checks, 0 errors |
| tb_chk_Reg_Multiplicand | 3 050 checks, 0 errors |
| tb_chk_Reg_Multiplier | 3 050 checks, 0 errors |
| tb_chk_Reg_Product | 3 017 checks, 0 errors |
| tb_mult_top | 10 079 operations, 10 083 LOAD checks, 322 632 iteration checks, 0 errors, latency 34 cycles, 2 notes (P1, P2) |
| tb_main | 5 correct, 0 errors |
| tb_ALU / tb_Contador / tb_Reg_* | run to `$finish` (stimulus only) |
| **Regression** | **PASS** |

**Latency:** `ready` rises 34 cycles after the edge that sees `start`: 1 cycle IDLE → LOAD, 1 load cycle and 32 iterations. It does not depend on the data.

### Does the testbench catch bugs? (mutation testing)

12 bugs were injected, one per copy of the RTL. All 12 were detected:

| # | Injected bug | Detected by |
|---|---|---|
| M01 | ALU: add → XOR | tb_chk_ALU, tb_mult_top |
| M02 | Contador: `finished` at 30 (31 repetitions) | tb_chk_Contador, tb_mult_top |
| M03 | Contador: does not saturate at 31 | tb_chk_Contador |
| M04 | Multiplicand: the shift inserts a 1 | tb_chk_Reg_Multiplicand, tb_mult_top |
| M05 | Multiplier: arithmetic shift | tb_chk_Reg_Multiplier, tb_mult_top |
| M06 | Multiplier: `bit_bajo` = Q[1] | tb_chk_Reg_Multiplier, tb_mult_top |
| M07 | Product: loses bit 0 on write | tb_chk_Reg_Product, tb_mult_top |
| M08 | main: Product not cleared in LOAD | tb_mult_top |
| M09 | main: adds even when Multiplier0 = 0 | tb_mult_top |
| M10 | main: multiplicand loaded in the left half | tb_mult_top |
| M11 | main: `ready` one cycle early | tb_mult_top |
| M12 | main: DONE returns to IDLE (result not held) | tb_mult_top |

M03 is only seen by the unit testbench. This is expected: the FSM leaves RUN when the counter reaches 31, so saturation is not visible from outside.

## 4. Implementation details (for manual review)

1. **Instance names** in `main`: `u_alu`, `u_reg_mcand`, `u_reg_mply`, `u_reg_prod`, `u_counter`. The testbenches instantiate `main` as `uut`.
2. **One iteration per cycle.** In RUN, `write_prod = bit_bajo` and `shift_en = 1`, so steps 1/1a, 2 and 3 of Fig. 3.4 happen on the same clock edge. The Product adds the multiplicand *before* it shifts, which matches the order in the book.
3. **Product clear.** In LOAD the Product is cleared through its write port (`write_prod = load_regs || write_prod`, `D = load_regs ? 0 : alu_out`), not through the reset.
4. **Multiplicand extension.** The 32-bit input is loaded as `{32'd0, multiplicand_in}`, in the right half, as the Fig. 3.3 legend says.
5. **Counter.** `Contador` counts on every iteration (`start = shift_en`, `pause = 0`) and is cleared with `reset || load_regs`. RUN goes to DONE on the cycle where Q = 31, so Q runs 0 … 31 and there are exactly 32 iterations.
6. **FSM.** The state is an `enum` (`IDLE`, `LOAD`, `RUN`, `DONE`) in a single `always_ff`; the control outputs come from an `always_comb` that depends only on the state and `bit_bajo`. `ready = (state == DONE)`.
7. **Reset.** Every register and the FSM use `reset`, asynchronous and active-high.
8. **TB, waveforms.** `tb_mult_top` writes a VCD only with `+define+DUMP_VCD`; in that mode it skips T03 to keep the file small.
9. **TB, original messages.** `run_verilator.sh` and `run_xsim.sh` count `tb_main`'s passes by searching for its message `Multiplicacion correcta`, so that string must not be changed.

## 5. Observations

- **P1. Operands are read one cycle after `start`.** The registers load at the end of LOAD, not on the edge that sees `start`. If the inputs change right after the pulse, the result uses the new values (in the test, 6 × 7 gave 10 000 because the inputs changed to 100 × 100). `tb_mult_top` reports it as a NOTE, not an error. Options: load on the same transition that sees `start`, or document that the inputs must stay stable until `ready`.
- **P2. With `start` held high, the unit restarts from DONE**, so `ready` lasts only one cycle per result. Also reported as a NOTE. Option: have DONE wait for `start` to go low.
- **O1. Combinational asynchronous clear.** The counter reset is `reset || load_regs`, a combinational signal driving an asynchronous reset. It works in simulation, but a synchronous clear is safer in hardware (no glitches).
- **O2. Unused subtraction.** `ALU` also implements `A − B`, but `main` ties OP = 0. `tb_chk_ALU` still checks both operations.
- **O3. Vivado flow not yet confirmed.** `run_xsim.sh`, `vivado_project.tcl` and `xsim_*.tcl` follow the same scheme as the divider's, but have only been checked with Verilator and Icarus. The testbenches use only standard SystemVerilog-2012. They should be run once in Vivado.

## 6. Traceability: book → module → test

| Book element | Module(s) | Test |
|---|---|---|
| Fig. 3.3 Multiplicand (shift left) | Reg_Multiplicand | tb_chk_Reg_Multiplicand, scoreboard, M04 |
| Fig. 3.3 Multiplier (shift right), Multiplier0 | Reg_Multiplier | tb_chk_Reg_Multiplier, scoreboard, M05, M06 |
| Fig. 3.3 64-bit ALU | ALU | tb_chk_ALU, scoreboard, M01 |
| Fig. 3.3 Product (write) | Reg_Product | tb_chk_Reg_Product, scoreboard, M07 |
| Fig. 3.3 legend (initial values) | main (LOAD) | LOAD checks, T01, M08, M10 |
| Fig. 3.4 steps 1 / 1a / 2 / 3 | main (RUN) | iteration scoreboard, T01–T03, M09 |
| Fig. 3.4 "32nd repetition?" | Contador, main | tb_chk_Contador, latency check, M02, M03 |
| Fig. 3.6 2 × 3 example | all | T01, `../Documentation/wave_2x3_fig3_6.png` |
| Handshake (`start`, `ready`) and reset | main | T04–T07, P1, P2, M11, M12 |
