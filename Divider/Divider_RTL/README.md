# 32-bit Sequential Restoring Divider: SystemVerilog RTL

Proyecto Corto 2 (divider). Implementation of **Architecture Document v0.2** (`Divider_Architecture_Document.docx`), based on Patterson & Hennessy, *COD RISC-V 2nd ed.*, Ch. 3, Figs. 3.8–3.10.

## 1. Structure (Section 4.9 of the document)

```
rtl/leaf/      Level 4: full_adder, dff_en, mux2_bit
rtl/blocks/    Level 3: reg_en, mux2, shr1, shl1, cond_inv, adder, counter, eq_cmp, zero_detect
rtl/           Level 2: divisor_reg, remainder_reg, quotient_reg, alu, control_fsm
rtl/           Level 1: divider_top
tb/            tb_divider_top.sv          (level-1 testbench, Section 3.3.1)
tb/unit/       tb_leaf_cells, tb_blocks, tb_divisor_reg, tb_remainder_reg,
               tb_quotient_reg, tb_alu, tb_control_fsm   (one TB per level)
sim/           rtl_files.f (compile order), run_xsim.sh, xsim_batch.tcl,
               xsim_gui.tcl, vivado_project.tcl, run_verilator.sh, plot_wave_n4.py
docs/          wave_N4_fig10.png (simulated waveform, comparable with Fig. 10)
```

One module per file; the file name is the module name.

## 2. How to simulate

**Vivado xsim (the document's tool, DD-14).** There are two options:
- GUI: in the Vivado Tcl console, run `source sim/vivado_project.tcl` and then *Run Behavioral Simulation*. The generic `N` is changed in `sim_1` (4, 8 or 32).
- Batch: with `settings64.sh` sourced, run `bash sim/run_xsim.sh` to run everything, or `bash sim/run_xsim.sh gui 4` to open the GUI with the Fig. 10 signals.

**Verilator ≥ 5.0.** `bash sim/run_verilator.sh [--vcd]`

## 3. Independent verification (VR-01)

The testbenches were written **before the RTL** and only from the document. No expected value was taken from the generated code. Every expected value comes from:

| What is compared | Source in the document |
|---|---|
| quotient / remainder | reference model `a / b`, `a % b` (VR-01) |
| busy cycles and done latency | B = 2N + 2 − popcount(q); done at B + 1 (FR-04, Table 29) |
| division by zero | q = '1, r = dividend, div_by_zero = 1, done after 1 cycle (FR-08) |
| vectors T01–T15 | Appendix B, Table 34 (including the busy column) |
| cycle-by-cycle trace of 7 ÷ 2 (N = 4) | Section 2.6, Table 6 and Fig. 10 |
| FSM | direct transcription of Tables 23 and 24 and Section 5.6 |
| registers, ALU and blocks | `next = …` equations in Tables 13–19 |
| SVA | invariants I1–I7 (4.7), illegal codes (8.2), protocol (7.3, 7.4, FR-06, FR-08, FR-09) |

The only internal signals that are read are the ones the document names: `rem_q`, `div_q`, `quo_q` (Table 12) and `state`, `cnt` (Section 5, Fig. 8).

### Results (Verilator 5.020, 2026-12-08)

| Testbench | Result |
|---|---|
| tb_leaf_cells | 416 checks, 0 errors |
| tb_blocks | 156 170 checks, 0 errors |
| tb_divisor_reg / remainder_reg / quotient_reg | ~5 000 random cycles each, 0 errors |
| tb_alu (W = 8 exhaustive, W = 64 random) | 362 147 checks, 0 errors |
| tb_control_fsm N = 4 and N = 32 | 200 000 checks each, 0 errors; all 10 rows of Table 23 covered (the load rows from all 4 states) |
| tb_divider_top N = 4 | 10 151 vectors (exhaustive + 10 000 random), 10 sequences, 0 failures, 0 SVA |
| tb_divider_top N = 8 | 42 791 vectors (exhaustive: 256 × 128), 8 sequences, 0 failures, 0 SVA |
| tb_divider_top N = 32 | Appendix B + 10 000 random, 8 sequences, 0 failures, 0 SVA |
| T06 (out of range, DD-08) | HW q = 0x2, r = 0x1, 64 busy cycles, matching what Table 34 predicts |

### Does the testbench catch bugs? (mutation testing)

12 bugs were injected into copies of the RTL. All 12 were detected:

| # | Injected bug | Detected by |
|---|---|---|
| M1 | q_bit = (state == RESTORE) | results (FAIL) + SVA I4 |
| M2 | iter_en without `!start` | tb_control_fsm (equivalent at level 1, see O1) |
| M3 | last = (cnt == N − 1) | SVA I4 / I7, results (FAIL) |
| M4 | ALU cin = 0 | results (FAIL) + SVA I4 |
| M5 | div_by_zero flag with en = 1 | SVA 8.2 (div_by_zero without done) |
| M6 | RESTORE never goes to DONE | SVA I5 (cnt > N + 1) |
| M7 | divisor_reg does not shift | SVA I2 |
| M8 | quotient not filled with 1s on div0 | results (FAIL) + SVA FR-08 |
| M9 | rem_we without `!start` | tb_control_fsm (equivalent at level 1, see O1) |
| M10 | wrong carry in full_adder | SVA I1 |
| M11 | neg = alu_y[2N−2] | SVA I1 |
| M12 | DONE → IDLE | SVA FR-06 (hold) |

(The first detector of each case is listed; the simulation stopped at the first `$error`.)

## 4. Implementation decisions the document does not fix (for manual review)

1. **Instance names** `u_divisor_reg`, `u_remainder_reg`, `u_quotient_reg`, `u_alu`, `u_control_fsm`. The TB only depends on the last one, and defines it in the `FSM_PATH` macro.
2. **counter**: besides `reg_en + adder`, a `mux2 #(W)` is used for the clear (`clr ? 0 : q + 1`) and `en = clr | en`. This gives `clr` priority over `en`, as Table 23 requires.
3. **AR-09**: there is no `+` or `−` on signals. They only appear in widths (`W-1`), genvar indices (`c[i+1]`) and localparams, which are evaluated at elaboration.
4. The **state** is stored in `reg_en #(2)` and converted to the `enum` with `state_t'(state_q)`. This way `state` and `next_state` show up by name in the waveform.
5. Every file has `` `timescale 1ns/1ps ``.
6. **TB, printing**: directed vectors and sequences always print a PASS/FAIL line. Random and exhaustive tests print only failures and progress; with `+VERBOSE` they print everything. Section 3.3.1 asks for one line per vector, but there are more than 40 000.
7. **TB, extra coverage**: exhaustive sweep for N ≤ 8; reset also during RESTORE; priority of rst over start; restart into div0; back-to-back with div0; start held with div0; additional protocol SVA.
8. **TB, SVA counting**: failures are counted with the `sva_fail()` function. This is a workaround for an internal Verilator 5.020 bug and does not change behaviour in xsim.

## 5. Notes on the document

- **O1.** In Table 24, the `!start` term in `iter_en` and `rem_we` is redundant at system level, because `load` has priority in every register (mutants M2 and M9 are equivalent). It was left as documented. Only the FSM unit TB observes it.
- **O2.** Fig. 8 calls the zero detector's output `is_zero` and Table 23 calls it `divisor_zero`. The RTL uses `is_zero`.
- **O3.** The busy column for T06 (64) does not follow the formula 2N + 2 − popcount(q_HW) = 65, because in the wrap-around case iteration 0 does not restore. This is consistent with T06 being "not checked", and the HW measures 64, the same as the table.

## 6. Traceability: requirement → module → test

| Req. | Module(s) | Test |
|---|---|---|
| FR-01 | alu, remainder_reg, quotient_reg, divisor_reg | T01–T05, T07–T13, T14 random/exhaustive, SVA I4 |
| FR-02 | all (parameter N) | regression with N = 4, 8 and 32 |
| FR-03 | control_fsm, datapath | automated Sec. 2.6 trace (N = 4), Fig. 10, `docs/wave_N4_fig10.png` |
| FR-04 | control_fsm (counter) | T16 (every vector), SVA I7 |
| FR-05 | registers (load) | T17 (operands are randomized after each start), T22 |
| FR-06 | registers (hold) | T18, SVA `a_hold` |
| FR-07 | control_fsm | T19 |
| FR-08 | control_fsm (zero_detect), quotient_reg | T15, SVA `a_start_z` |
| FR-09 | all | T20, SVA `a_reset` |
| AR-04 / AR-05 | alu, control_fsm, remainder_reg | T06–T10, SVA I6, Sec. 2.6 trace |
| AR-06 / AR-07 / AR-08 / AR-09 | all | code review and lint (`verilator --lint-only -Wall`) |
