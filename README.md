# Multiplier and Divider Implementation in RISC-V 32I

Proyecto Corto 2 — Digital Systems Design, Tecnológico de Costa Rica.

Students: Daniela Pacheco Naranjo,
          Maria Paula Ramírez Vílchez,
          Sebastián Meneses Castillo.
          
This repository has the two sequential arithmetic units from Chapter 3 of
Patterson & Hennessy, *Computer Organization and Design RISC-V Edition* (2nd ed.).
They were written in SystemVerilog and are meant for simulation.

| Unit | Folder | Book reference | Operation |
|---|---|---|---|
| **Multiplier** | [`Multiplier/`](Multiplier/) | Sec. 3.3, Figs. 3.3, 3.4, 3.6 (first version) | 32 × 32 → 64-bit unsigned product |
| **Divider** | [`Divider/`](Divider/) | Sec. 3.4, Figs. 3.8, 3.9, 3.10 (restoring division) | N ÷ N → N-bit quotient + N-bit remainder, unsigned (N = 32 by default) |

Both units follow the book's hardware as it is drawn. They use shift registers, one
ALU and a control FSM that runs one iteration per clock cycle. Each folder has its own
README with the full details. This page gives an overview and shows how to run everything.

---

## Repository layout

```
.
├── Multiplier/
│   ├── Project specification/   Proyecto_Corto_02.pdf (assignment)
│   ├── Documentation/
│   │   ├── Multiplier_Architecture_Document.docx
│   │   ├── Verificacion por modulo del multiplicador - formas de onda.pdf
│   │   ├── wave_2x3_fig3_6.png, wave_2x3_full.png   2 × 3 traces (compare with Fig. 3.6)
│   │   └── waves/               fig01 … fig14, per-module waveform figures
│   ├── Multiplier_RTL/
│   │   ├── rtl/                 ALU, Contador, Reg_Multiplicand, Reg_Multiplier, Reg_Product, main (top)
│   │   ├── tb/                  tb_mult_top (self-checking top) + original stimulus testbenches
│   │   ├── tb/unit/             tb_chk_* — one self-checking testbench per module
│   │   └── sim/                 xsim / Vivado / Verilator scripts, waveform plotting
│   └── README.md                multiplier details and verification report
│
├── Divider/
│   ├── Project specification/   Proyecto_Corto_02.pdf (assignment)
│   ├── Documentation/
│   │   ├── Functional_markdown_divider.md
│   │   ├── Divider_Architecture_Document.docx
│   │   └── Verificación por módulo del divisor - formas de onda.pdf
│   ├── Diagrams/                block diagrams (.pptx)
│   ├── Divider_RTL/
│   │   ├── rtl/leaf/            Level 4: full_adder, dff_en, mux2_bit
│   │   ├── rtl/blocks/          Level 3: reg_en, mux2, shr1, shl1, cond_inv, adder, counter, eq_cmp, zero_detect
│   │   ├── rtl/                 Level 2: divisor_reg, remainder_reg, quotient_reg, alu, control_fsm
│   │   │                        Level 1: divider_top
│   │   ├── tb/, tb/unit/        system-level and per-module testbenches
│   │   ├── sim/                 xsim / Vivado / Verilator scripts, waveform plotting
│   │   ├── docs/waves/          per-module waveform figures
│   │   └── README.md            detailed RTL and verification notes 
│   └── README.md                divider details and verification report
│
└── README.md                    this file
```

In both units, each RTL file holds one module and is named after it. The compile
order is in `*/…_RTL/sim/rtl_files.f`.

## The two units at a glance

| | Multiplier (`main`) | Divider (`divider_top`) |
|---|---|---|
| Width | fixed 32-bit operands, 64-bit product | parameter `N` (32 default; also verified with 4 and 8) |
| Datapath | 64-bit Multiplicand (shifts left), 32-bit Multiplier (shifts right), 64-bit ALU, 64-bit Product | 2N-bit Divisor (shifts right), 2N-bit Remainder, N-bit Quotient (shifts left), 2N-bit add/sub ALU |
| Control FSM | `IDLE → LOAD → RUN → DONE` + 6-bit counter | `IDLE → RUN ⇄ RESTORE → DONE` + iteration counter |
| Handshake | `start` → `ready` | `start` → `busy` → `done` (+ `div_by_zero`) |
| Reset | `reset`, asynchronous, active-high | `rst`, synchronous, active-high |
| Latency | always 34 cycles (1 IDLE→LOAD + 1 load + 32 iterations) | N + 2 to 2N + 2 cycles (34 to 66 for N = 32), depends on the data |
| `start` while working | ignored | restarts with the new operands |
| Coding style | behavioural registers and ALU | fully structural, down to full adders, flip-flops and 1-bit muxes; no `+`/`−` on signals |

### Multiplier interface

```systemverilog
module main (
  input  logic        clk,
  input  logic        reset,            // asynchronous, active-high
  input  logic        start,            // one-cycle pulse
  input  logic [31:0] multiplicand_in,
  input  logic [31:0] multiplier_in,
  output logic [63:0] product_out,
  output logic        ready             // high while the result is valid (DONE)
);
```

Pulse `start` for one cycle and keep the operands stable until `ready` goes high.
The operands are captured in the LOAD state, one cycle after `start`.

### Divider interface

```systemverilog
module divider_top #(parameter int N = 32) (
  input  logic         clk,
  input  logic         rst,             // synchronous, active-high
  input  logic         start,           // level-sensitive load command
  input  logic [N-1:0] dividend,
  input  logic [N-1:0] divisor,
  output logic [N-1:0] quotient,
  output logic [N-1:0] remainder,
  output logic         busy,            // high while dividing
  output logic         done,            // high while results are valid
  output logic         div_by_zero      // set together with done when divisor = 0
);
```

Raise `start` for one cycle. The operands are captured on that edge. When `done`
goes high, read `quotient` and `remainder`. A division by zero finishes one cycle
later with `quotient = all 1s`, `remainder = dividend` and `div_by_zero = 1`.

## Running the simulations

### Requirements

- **Vivado** (xsim) is the reference simulator. Source `settings64.sh` first.
- **Verilator ≥ 5.0** for the regression scripts. The multiplier was also checked with Icarus Verilog 12.
- **Python 3 + matplotlib** to make the waveform figures.

Every script moves to its own `*_RTL/` folder, so you can run all of them from the repository root.

### Full regression with Verilator

```bash
bash Multiplier/Multiplier_RTL/sim/run_verilator.sh       # prints REGRESSION: PASS / FAIL
bash Divider/Divider_RTL/sim/run_verilator.sh             # prints REGRESSION: PASS / FAIL
```

Add `--vcd` to either command to also save a VCD of the top-level testbench.

### Vivado xsim (batch)

```bash
bash Multiplier/Multiplier_RTL/sim/run_xsim.sh            # every multiplier testbench
bash Multiplier/Multiplier_RTL/sim/run_xsim.sh gui        # tb_mult_top in the GUI (2 × 3, Fig. 3.6)

bash Divider/Divider_RTL/sim/run_xsim.sh                  # every unit TB + tb_divider_top for N = 4, 8, 32
bash Divider/Divider_RTL/sim/run_xsim.sh gui 4            # tb_divider_top, N = 4, in the GUI
```

### Vivado GUI

In the Vivado Tcl console:

```tcl
source Multiplier/Multiplier_RTL/sim/vivado_project.tcl   # sim top = tb_mult_top
source Divider/Divider_RTL/sim/vivado_project.tcl         # sim top = tb_divider_top (N = 4)
source Divider/Divider_RTL/sim/vivado_unit_sims.tcl       # optional: one simset per divider unit TB
```

Then run *Run Behavioral Simulation*.

### Waveform figures

```bash
bash Multiplier/Multiplier_RTL/sim/gen_waveforms.sh       # PNGs to Multiplier_RTL/docs/waves/
bash Divider/Divider_RTL/sim/gen_waveforms.sh             # PNGs to Divider_RTL/docs/waves/
```

The multiplier figures that are already generated are in `Multiplier/Documentation/waves/`.

## Verification summary

The testbenches for both units were written from the assignment, the textbook and
the architecture documents, not from the RTL. Expected values come from reference
models (`a * b`, `a / b`, `a % b`) and from cycle-by-cycle traces taken from the
book (Fig. 3.6 for 2 × 3, and the 7 ÷ 2 trace with N = 4 for the divider).

To check that the testbenches really catch bugs, 12 bugs were injected into each
unit on purpose (mutation testing). All 24 were detected.

| Unit | Testbench | Result |
|---|---|---|
| Multiplier | `tb_chk_ALU`, `tb_chk_Contador`, `tb_chk_Reg_*` | PASS (≈ 17 000 checks in total) |
| Multiplier | `tb_mult_top` | PASS — 10 079 operations, 322 632 iterations checked against Fig. 3.4, 0 errors |
| Divider | `tb_leaf_cells`, `tb_blocks`, `tb_alu`, register and FSM unit TBs | PASS — 0 errors |
| Divider | `tb_divider_top` N = 4 / 8 | exhaustive + random, 0 failures, 0 assertion errors |
| Divider | `tb_divider_top` N = 32 | test-vector table + 10 000 random, 0 failures, 0 assertion errors |

The full tables are in [`Multiplier/README.md`](Multiplier/README.md) and
[`Divider/README.md`](Divider/README.md). The per-module waveform reports are the PDFs
in each `Documentation/` folder.

## Known limitations

- **Divider:** only divisors from 1 to 2^(N−1) − 1 are valid. The book's datapath
  decides with the sign bit of the 2N-bit remainder, so a divisor with its MSB set can
  give a wrong result. This is a documented consequence of following Fig. 3.8 as is.
- **Multiplier:** the operands are read one cycle after `start`, so they must stay
  stable until `ready` goes high. If `start` is held high, the unit restarts from DONE.
  The counter is cleared through a combinational signal on its asynchronous reset.
  This works in simulation, but a synchronous clear would be safer in hardware.
- **Multiplier:** the xsim and Vivado scripts use the same flow as the divider's, but
  they have only been checked with Verilator and Icarus. They still need one run in Vivado.

## Branches

| Branch | Content |
|---|---|
| `main` | both units (this layout) |
| `divider-V1` | divider development |
| `Multiplier` | multiplier development |

## References

- D. A. Patterson and J. L. Hennessy, *Computer Organization and Design RISC-V Edition:
  The Hardware/Software Interface*, 2nd ed., Morgan Kaufmann, Chapter 3
  (Sec. 3.3 Multiplication, Sec. 3.4 Division).
- `Proyecto_Corto_02.pdf` — course assignment (copy in each `Project specification/` folder).
- `Multiplier_Architecture_Document.docx` and `Divider_Architecture_Document.docx` — the architecture documents.
