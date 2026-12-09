# 32-bit sequential multiplier: RTL in SystemVerilog

Short Project 2, multiplier part. This is the hardware for the **first version** in Patterson & Hennessy, *COD RISC-V 2nd ed.*, Ch. 3:
- Fig. 3.3: 64-bit Multiplicand that shifts left, 64-bit ALU, 64-bit Product, and 32-bit Multiplier that shifts right.
- Fig. 3.4: the algorithm.

The RTL was written by my teammate and was left unchanged. This folder adds the verification.

## 1. Structure

```
rtl/           ALU, Contador, Reg_Multiplicand, Reg_Multiplier, Reg_Product, main (top)
tb/            tb_mult_top.sv                  self-checking top-level testbench (new)
               tb_main, tb_ALU, tb_Contador,   original testbenches (stimulus for viewing waveforms;
               tb_Reg_*                        tb_main checks 5 products)
tb/unit/       tb_chk_ALU, tb_chk_Contador, tb_chk_Reg_Multiplicand,
               tb_chk_Reg_Multiplier, tb_chk_Reg_Product   (self-checking, one per module)
sim/           rtl_files.f (compile order), run_xsim.sh, xsim_batch.tcl, xsim_gui.tcl,
               vivado_project.tcl, run_verilator.sh, plot_wave.py
docs/waves/    fig01..fig14 (figures for the verification document, sim/gen_waveforms.sh)
docs/          wave_2x3_fig3_6.png  (first iterations of 2 × 3, comparable to Fig. 3.6)
               wave_2x3_full.png    (full operation: LOAD + 32 iterations)
```

## 2. How to simulate

**Vivado xsim.** There are two options:
- **GUI:** in the Vivado Tcl console, run `source sim/vivado_project.tcl` and then *Run Behavioral Simulation*.
  - The simulation top is `tb_mult_top`.
  - To run a different testbench: right-click it → *Set as Top*.
- **Batch:** with `settings64.sh` sourced, run:
  - `bash sim/run_xsim.sh` to run all testbenches;
  - `bash sim/run_xsim.sh gui` to open the GUI showing the Fig. 3.3 registers during 2 × 3.

**Verilator ≥ 5.0:** `bash sim/run_verilator.sh [--vcd]`.
- `--vcd` adds a short run that generates the VCD; plot it afterwards with `python3 sim/plot_wave.py build/tb_mult_top_wave/tb_mult_top.vcd docs/`.

**Waveforms for the verification document:** `bash sim/gen_waveforms.sh`.
- Copies each self-checking testbench to `build_waves/` with `$dumpfile/$dumpvars`, simulates it with Verilator `--trace`, and draws the 14 figures in `docs/waves/` with `sim/wave_plot.py` (VCD reader in `sim/vcd.py`).
- Each unit testbench starts with a deterministic section that reproduces its column of Fig. 3.6 (2 × 3); the reference model is named `exp_*` so it appears next to the module's output.

## 3. Independent verification

The new testbenches were written from the assignment and the textbook, not from the RTL. Each expected value comes from:

| What is compared | Source |
|---|---|
| product | reference model `{32'b0,a} * {32'b0,b}` (unsigned, 64 bits) |
| each iteration, cycle by cycle | Fig. 3.4: 1. test Multiplier0 → 1a. Product += Multiplicand → 2. Multiplicand <<= 1 → 3. Multiplier >>= 1 |
| number of repetitions | exactly 32 per operation (Fig. 3.4, "32nd repetition?") |
| initial values | Fig. 3.3 legend: multiplicand in the right half and product at 0 |
| final values | Multiplier = 0 and Multiplicand = a·2³² after 32 shifts |
| 2 × 3 trace | Fig. 3.6 (iterations 0–4, extended to 32/64 bits) |
| modules | behavior of each block in Fig. 3.3 (shift register, ALU, counter) |

**`tb_mult_top` tests:**
- T01: Fig. 3.6.
- T02: corner cases: 0, maximum, 2^31 × 2^31, AAAA/5555 patterns, and maximum × 2^k in both directions.
- T03: 10,000 random operations, mixed with narrow operands.
- T04: back-to-back operations.
- T05: the result holds while waiting in DONE.
- T06: reset in the middle of an operation.
- T07: a `start` while busy is ignored.
- In addition, on every iteration cycle a scoreboard compares the three registers against Fig. 3.4.

Internal signals that are read: `multiplicand_q`, `multiplier_q`, `product_q` (the Fig. 3.3 registers), and `load_regs` and `shift_en` (to know when a load or an iteration happens).

**Do the testbenches actually catch bugs?** 12 bugs were injected on purpose, one per copy of the RTL, and all 12 were detected:

| # | Injected bug | Caught by |
|---|---|---|
| M01 | ALU: add → XOR | tb_chk_ALU, tb_mult_top |
| M02 | Contador: `finished` at 30 (31 repetitions) | tb_chk_Contador, tb_mult_top |
| M03 | Contador: does not saturate at 31 | tb_chk_Contador |
| M04 | Multiplicand: the shift inserts a 1 | tb_chk_Reg_Multiplicand, tb_mult_top |
| M05 | Multiplier: arithmetic shift | tb_chk_Reg_Multiplier, tb_mult_top |
| M06 | Multiplier: `bit_bajo` = Q[1] | tb_chk_Reg_Multiplier, tb_mult_top |
| M07 | Product: loses bit 0 on write | tb_chk_Reg_Product, tb_mult_top |
| M08 | main: product not cleared in LOAD | tb_mult_top |
| M09 | main: adds even when Multiplier0 = 0 | tb_mult_top |
| M10 | main: multiplicand in the left half | tb_mult_top |
| M11 | main: `ready` one cycle early | tb_mult_top |
| M12 | main: DONE returns to IDLE (does not hold the result) | tb_mult_top |

M03 is only seen by the unit testbench. This is expected: the FSM leaves RUN when the counter reaches 31, so saturation is not visible from outside.

## 4. Results (Verilator 5.020; repeated with Icarus Verilog 12)

```
tb_chk_ALU                 RESULT: PASS   (6,011 checks)
tb_chk_Contador            RESULT: PASS   (2,055 checks)
tb_chk_Reg_Multiplicand    RESULT: PASS   (3,050 checks)
tb_chk_Reg_Multiplier      RESULT: PASS   (3,050 checks)
tb_chk_Reg_Product         RESULT: PASS   (3,017 checks)
tb_mult_top                RESULT: PASS   (10,079 operations, 322,632 iterations checked, 0 errors, latency 34 cycles)
tb_main                    5 correct, 0 errors
tb_ALU / tb_Contador / tb_Reg_*   run to $finish (stimulus only)
REGRESSION: PASS
```

**Latency:** `ready` rises 34 cycles after the edge that sees `start`. That is 1 cycle IDLE→LOAD, 1 load cycle, and 32 iterations, and it does not depend on the data.

## 5. Interface protocol (not specified by the assignment)

`tb_mult_top` assumes that:
- `start` is a one-cycle pulse;
- the operands stay stable until `ready` rises.

Outside that protocol, the testbench reports two **NOTES**, which do not count as errors:

- **P1. Operands are read one cycle after `start`.** The registers are loaded at the end of the LOAD state. If the inputs change right after the pulse, the result comes out with the new values: 6 × 7 gave 10,000 because the inputs changed to 100 × 100.
  - *Options:* load the registers on the same transition where `start` is seen, or document that the inputs must stay stable.
- **P2. With `start` held high, the machine restarts from DONE.** In that case `ready` lasts only one cycle per result.
  - *Option:* have DONE wait for `start` to go low.

**Another observation:** the counter reset is `reset || load_regs`, a combinational signal driving an asynchronous reset. It works in simulation, but in hardware a synchronous clear is preferable to avoid glitches.

## 6. Pending

The xsim and Vivado scripts (`run_xsim.sh`, `vivado_project.tcl`, `xsim_*.tcl`) follow the same scheme as the divider's, but were not tested here because Vivado is not available. The testbenches use only standard SystemVerilog-2012 and compile without errors in Verilator and Icarus. They should be run once in Vivado to confirm.
