# 32-bit Sequential Restoring Divider (SystemVerilog)

Proyecto Corto 2 — Digital Systems Design, Tecnológico de Costa Rica.
Divider half of the *Multiplier and Divider implementation in RISC-V 32I* project (branch `divider-V1`).

An unsigned, parametrised, multi-cycle divider built from the hardware in
Patterson & Hennessy, *Computer Organization and Design RISC-V Edition* (2nd ed.),
Chapter 3, Figs. 3.8–3.10. The design follows the book as is (64-bit divisor and
remainder registers, sign-bit test, add-back restore) and is fully structural:
every block is built from lower-level modules down to full adders, flip-flops
and 1-bit muxes.

---

## Features

- Divides an `N`-bit unsigned dividend by an `N`-bit unsigned divisor (`N = 32` by default; also verified with `N = 4` and `N = 8`).
- Produces an `N`-bit quotient and an `N`-bit remainder: `dividend = quotient × divisor + remainder`, `remainder < divisor`.
- Simple handshake: `start` → `busy` → `done`. Results stay valid until the next `start`.
- Divide-by-zero is detected up front and finishes in one cycle with a `div_by_zero` flag.
- Synchronous, active-high reset.
- Simulation target (Vivado xsim is the reference simulator; Verilator ≥ 5.0 is also supported).

## Repository layout

```
Divider/
├── Project specification/   Proyecto_Corto_02.pdf (assignment)
├── Documentation/
│   ├── Functional_markdown_divider.md                  functional description (starting point)
│   ├── Divider_Architecture_Document.docx              architecture document v0.2 (requirements, tables, figures)
│   └── Verificación por módulo del divisor - formas de onda.pdf   per-module waveform report
├── Diagrams/                block diagrams (.pptx)
└── Divider_RTL/
    ├── rtl/leaf/            Level 4: full_adder, dff_en, mux2_bit
    ├── rtl/blocks/          Level 3: reg_en, mux2, shr1, shl1, cond_inv, adder, counter, eq_cmp, zero_detect
    ├── rtl/                 Level 2: divisor_reg, remainder_reg, quotient_reg, alu, control_fsm
    │                        Level 1: divider_top
    ├── tb/                  tb_divider_top.sv (system-level testbench)
    ├── tb/unit/             one testbench per level / module
    ├── sim/                 simulation scripts (xsim, Vivado, Verilator, waveform plots)
    ├── docs/                waveform images (docs/waves/*.png, wave_N4_fig10.png)
    └── README.md            detailed RTL / verification notes (Spanish)
```

One module per file; the file name is the module name. Compile order is listed in
`Divider_RTL/sim/rtl_files.f`.

## Architecture

```
             dividend      divisor
                │             │
        ┌───────▼───┐   ┌─────▼───────┐        ┌──────────────┐
        │ remainder │   │  divisor    │        │ control_fsm  │◄── start, rst
        │  _reg 2N  │   │ _reg 2N (>>)│        │ IDLE/RUN/    │
        └───┬───▲───┘   └─────┬───────┘        │ RESTORE/DONE │──► busy, done,
            │   │             │                │ + counter    │    div_by_zero
            │   └──── alu 2N ◄┘                └──────┬───────┘
            └────────►(sub / add)── neg ──────────────┘
                                                      │ q_bit
                                        ┌─────────────▼──┐
                                        │ quotient_reg N │──► quotient
                                        │      (<<)      │
                                        └────────────────┘
```

| Level | Modules | Role |
|---|---|---|
| 1 | `divider_top` | Wiring only: connects the five level-2 blocks |
| 2 | `divisor_reg` | 2N-bit register, loaded with `{divisor, N'b0}`, shifts right each iteration |
|   | `remainder_reg` | 2N-bit register, loaded with `{N'b0, dividend}`, written with the ALU result |
|   | `quotient_reg` | N-bit register, shifts left inserting `q_bit` (filled with 1s on divide-by-zero) |
|   | `alu` | 2N-bit adder/subtractor (`rem − div` in RUN, `rem + div` in RESTORE) |
|   | `control_fsm` | State machine, iteration counter, zero detector, `div_by_zero` flag |
| 3 | `reg_en`, `mux2`, `shr1`, `shl1`, `cond_inv`, `adder`, `counter`, `eq_cmp`, `zero_detect` | Parametrised building blocks |
| 4 | `full_adder`, `dff_en`, `mux2_bit` | Leaf cells |

No `+` or `−` operators are applied to signals anywhere in the RTL; all arithmetic
goes through the structural `adder` built from `full_adder` cells.

### Algorithm (Fig. 3.9, restoring division)

Initialise: `quotient = 0`, `remainder = dividend` (zero-extended to 2N bits),
`divisor register = divisor << N`. Then repeat N + 1 times (33 for N = 32):

1. `remainder ← remainder − divisor`
2. If `remainder ≥ 0`: shift the quotient left inserting 1.
   If `remainder < 0`: restore (`remainder ← remainder + divisor`), shift the quotient left inserting 0.
3. Shift the divisor register right by 1.

In hardware the restore takes its own cycle (`RESTORE` state), so a subtraction that
goes negative costs two cycles and one that does not costs one.

### Control FSM

| State | Meaning | Next |
|---|---|---|
| `IDLE` | after reset, waiting for `start` | `RUN` on `start` |
| `RUN` | subtract; if result ≥ 0 shift in a 1 | `RESTORE` if negative, `DONE` on last iteration, else `RUN` |
| `RESTORE` | add the divisor back, shift in a 0 | `DONE` on last iteration, else `RUN` |
| `DONE` | results valid, held | stays until next `start` |

`start` has priority from any state: it reloads the registers and goes to `RUN`
(or straight to `DONE` if `divisor = 0`).

## Interface

```systemverilog
module divider_top #(parameter int N = 32) (
  input  logic         clk,
  input  logic         rst,          // synchronous, active-high
  input  logic         start,        // level-sensitive load command
  input  logic [N-1:0] dividend,
  input  logic [N-1:0] divisor,
  output logic [N-1:0] quotient,
  output logic [N-1:0] remainder,
  output logic         busy,         // high while RUN / RESTORE
  output logic         done,         // high while results are valid
  output logic         div_by_zero   // set together with done when divisor = 0
);
```

### Usage

1. Drive `dividend` and `divisor`, raise `start` for one clock cycle. The operands are captured on that edge; they can change afterwards.
2. `busy` goes high for the duration of the division.
3. When `done` goes high, read `quotient` and `remainder`. They stay valid (and `done` stays high) until the next `start`.

Notes:

- `start` is level-sensitive: holding it high keeps reloading the operands, and asserting it while `busy` restarts the division with the new operands.
- **Latency:** `busy` lasts `2N + 2 − popcount(quotient)` cycles, i.e. between N + 2 and 2N + 2 cycles (34 to 66 for N = 32).
- **Divide-by-zero:** `quotient = all 1s`, `remainder = dividend`, `div_by_zero = 1`, `done` one cycle after `start`.
- **Valid divisor range:** `1 … 2^(N−1) − 1`. Because the book's datapath decides with the sign bit of a 2N-bit remainder, a divisor with its MSB set can wrap around and give a wrong result. This is a documented limitation of following Fig. 3.8 as is, not a bug.

## Simulation

All scripts can be run from any directory; they move to `Divider_RTL/` themselves.

**Vivado xsim (reference flow)** — with Vivado's `settings64.sh` sourced:

```bash
bash Divider_RTL/sim/run_xsim.sh          # every unit TB + tb_divider_top for N = 4, 8, 32
bash Divider_RTL/sim/run_xsim.sh gui 4    # tb_divider_top, N = 4, in the xsim GUI
```

**Vivado GUI** — in the Vivado Tcl console:

```tcl
source Divider_RTL/sim/vivado_project.tcl     # simulation-only project, sim top = tb_divider_top (N = 4)
source Divider_RTL/sim/vivado_unit_sims.tcl   # optional: one simset per unit testbench
```

Change the `N` generic of `sim_1` to 4, 8 or 32. For a unit test, *Make Active* its simset; then run *Run Behavioral Simulation*.
`sim/waves/wave_<testbench>.tcl` loads the relevant signals for each one.

**Verilator ≥ 5.0:**

```bash
bash Divider_RTL/sim/run_verilator.sh         # full regression, prints REGRESSION: PASS/FAIL
bash Divider_RTL/sim/run_verilator.sh --vcd   # also dumps tb_divider_top.vcd (N = 4)
```

**Waveform figures** (Verilator + Python 3 with matplotlib):

```bash
bash Divider_RTL/sim/gen_waveforms.sh         # writes Divider_RTL/docs/waves/*.png
```

## Verification summary

The testbenches were written from the architecture document, not from the RTL:
expected values come from a reference model (`a / b`, `a % b`), the latency formula,
the test-vector table (Appendix B) and the cycle-by-cycle trace of 7 ÷ 2 with N = 4
(Section 2.6 / Fig. 10). SystemVerilog assertions check datapath invariants and the
handshake protocol.

| Testbench | Result (Verilator 5.020) |
|---|---|
| `tb_leaf_cells` | 416 checks, 0 errors |
| `tb_blocks` | 156 170 checks, 0 errors |
| `tb_divisor_reg` / `tb_remainder_reg` / `tb_quotient_reg` | ~5 000 random cycles each, 0 errors |
| `tb_alu` | 362 147 checks (exhaustive W = 8, random W = 64), 0 errors |
| `tb_control_fsm` (N = 4, 32) | 200 000 checks each, 0 errors |
| `tb_divider_top` N = 4 | 10 151 vectors (exhaustive + random), 0 failures, 0 SVA |
| `tb_divider_top` N = 8 | 42 791 vectors (exhaustive), 0 failures, 0 SVA |
| `tb_divider_top` N = 32 | Appendix B + 10 000 random, 0 failures, 0 SVA |

The testbench was also mutation-tested: 12 deliberately injected RTL bugs were all
caught. Details, design notes and the requirement → module → test traceability
table are in [`Divider_RTL/README.md`](Divider_RTL/README.md); per-module waveforms
are in `Documentation/Verificación por módulo del divisor - formas de onda.pdf`.

## References

- D. A. Patterson and J. L. Hennessy, *Computer Organization and Design RISC-V Edition: The Hardware/Software Interface*, 2nd ed., Morgan Kaufmann. Chapter 3, Section 3.4 (Division), Figs. 3.8–3.10.
- `Project specification/Proyecto_Corto_02.pdf`, course assignment.
- `Documentation/Divider_Architecture_Document.docx`, architecture document v0.2.
