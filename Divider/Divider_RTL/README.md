# Divisor secuencial restaurador de 32 bits: RTL en SystemVerilog

Proyecto Corto 2 (divisor). Implementación del **Architecture Document v0.2** (`Divider_Architecture_Document.docx`), basado en Patterson & Hennessy, *COD RISC-V 2nd ed.*, Cap. 3, Figs. 3.8–3.10.

## 1. Estructura (Sección 4.9 del documento)

```
rtl/leaf/      Nivel 4: full_adder, dff_en, mux2_bit
rtl/blocks/    Nivel 3: reg_en, mux2, shr1, shl1, cond_inv, adder, counter, eq_cmp, zero_detect
rtl/           Nivel 2: divisor_reg, remainder_reg, quotient_reg, alu, control_fsm
rtl/           Nivel 1: divider_top
tb/            tb_divider_top.sv          (testbench de nivel 1, Sección 3.3.1)
tb/unit/       tb_leaf_cells, tb_blocks, tb_divisor_reg, tb_remainder_reg,
               tb_quotient_reg, tb_alu, tb_control_fsm   (un TB por nivel)
sim/           rtl_files.f (orden de compilación), run_xsim.sh, xsim_batch.tcl,
               xsim_gui.tcl, vivado_project.tcl, run_verilator.sh, plot_wave_n4.py
docs/          wave_N4_fig10.png (forma de onda simulada, comparable con la Fig. 10)
```

Un módulo por archivo; el nombre del archivo es el nombre del módulo.

## 2. Cómo simular

**Vivado xsim (herramienta del documento, DD-14).** Hay dos opciones:
- Interfaz gráfica: en la consola Tcl de Vivado ejecutar `source sim/vivado_project.tcl` y luego *Run Behavioral Simulation*. El generic `N` se cambia en `sim_1` (4, 8 o 32).
- Batch: con `settings64.sh` cargado, ejecutar `bash sim/run_xsim.sh` para correr todo, o `bash sim/run_xsim.sh gui 4` para abrir la GUI con las señales de la Fig. 10.

**Verilator ≥ 5.0.** `bash sim/run_verilator.sh [--vcd]`

## 3. Verificación independiente (VR-01)

Los testbenches se escribieron **antes que el RTL** y solo a partir del documento. Ningún valor esperado se obtuvo del código generado. Cada valor esperado sale de:

| Qué se compara | Fuente en el documento |
|---|---|
| quotient / remainder | modelo de referencia `a / b`, `a % b` (VR-01) |
| ciclos de busy y latencia de done | B = 2N + 2 − popcount(q); done en B + 1 (FR-04, Tabla 29) |
| división entre cero | q = '1, r = dividend, div_by_zero = 1, done tras 1 ciclo (FR-08) |
| vectores T01–T15 | Apéndice B, Tabla 34 (incluida la columna busy) |
| traza ciclo a ciclo de 7 ÷ 2 (N = 4) | Sección 2.6, Tabla 6 y Fig. 10 |
| FSM | transcripción directa de las Tablas 23 y 24 y de la Sección 5.6 |
| registros, ALU y bloques | ecuaciones `next = …` de las Tablas 13–19 |
| SVA | invariantes I1–I7 (4.7), códigos ilegales (8.2), protocolo (7.3, 7.4, FR-06, FR-08, FR-09) |

Las únicas señales internas que se leen son las que nombra el documento: `rem_q`, `div_q`, `quo_q` (Tabla 12) y `state`, `cnt` (Sección 5, Fig. 8).

### Resultados (Verilator 5.020, 2026-12-08)

| Testbench | Resultado |
|---|---|
| tb_leaf_cells | 416 comprobaciones, 0 errores |
| tb_blocks | 156 170 comprobaciones, 0 errores |
| tb_divisor_reg / remainder_reg / quotient_reg | ~5 000 ciclos aleatorios cada uno, 0 errores |
| tb_alu (W = 8 exhaustivo, W = 64 aleatorio) | 362 147 comprobaciones, 0 errores |
| tb_control_fsm N = 4 y N = 32 | 200 000 comprobaciones cada uno, 0 errores; las 10 filas de la Tabla 23 cubiertas (las de carga, desde los 4 estados) |
| tb_divider_top N = 4 | 10 151 vectores (exhaustivo + 10 000 aleatorios), 10 secuencias, 0 fallos, 0 SVA |
| tb_divider_top N = 8 | 42 791 vectores (exhaustivo: 256 × 128), 8 secuencias, 0 fallos, 0 SVA |
| tb_divider_top N = 32 | Apéndice B + 10 000 aleatorios, 8 secuencias, 0 fallos, 0 SVA |
| T06 (fuera de rango, DD-08) | HW q = 0x2, r = 0x1, 64 ciclos de busy, igual a lo que predice la Tabla 34 |

### ¿El testbench detecta errores? (mutation testing)

Se inyectaron 12 bugs en copias del RTL. Los 12 se detectaron:

| # | Bug inyectado | Lo detectó |
|---|---|---|
| M1 | q_bit = (state == RESTORE) | resultados (FAIL) + SVA I4 |
| M2 | iter_en sin `!start` | tb_control_fsm (en el nivel 1 es equivalente, ver O1) |
| M3 | last = (cnt == N − 1) | SVA I4 / I7, resultados (FAIL) |
| M4 | cin de la ALU = 0 | resultados (FAIL) + SVA I4 |
| M5 | flag div_by_zero con en = 1 | SVA 8.2 (div_by_zero sin done) |
| M6 | RESTORE nunca pasa a DONE | SVA I5 (cnt > N + 1) |
| M7 | divisor_reg no desplaza | SVA I2 |
| M8 | quotient no se llena con 1s en div0 | resultados (FAIL) + SVA FR-08 |
| M9 | rem_we sin `!start` | tb_control_fsm (equivalente en el nivel 1, ver O1) |
| M10 | carry incorrecto en full_adder | SVA I1 |
| M11 | neg = alu_y[2N−2] | SVA I1 |
| M12 | DONE → IDLE | SVA FR-06 (hold) |

(Se indica el primer detector de cada caso; la simulación se detuvo en el primer `$error`.)

## 4. Decisiones de implementación que el documento no fija (para la revisión manual)

1. **Nombres de instancia** `u_divisor_reg`, `u_remainder_reg`, `u_quotient_reg`, `u_alu`, `u_control_fsm`. El TB solo depende del último, y lo define en la macro `FSM_PATH`.
2. **counter**: además de `reg_en + adder` se usa un `mux2 #(W)` para el borrado (`clr ? 0 : q + 1`) y `en = clr | en`. Así `clr` tiene prioridad sobre `en`, como pide la Tabla 23.
3. **AR-09**: no hay `+` ni `−` sobre señales. Solo aparecen en anchos (`W-1`), índices de genvar (`c[i+1]`) y localparams, que se evalúan en elaboración.
4. El **estado** se guarda en `reg_en #(2)` y se convierte al `enum` con `state_t'(state_q)`. Así `state` y `next_state` aparecen con su nombre en la forma de onda.
5. Todos los archivos llevan `` `timescale 1ns/1ps ``.
6. **TB, impresión**: los vectores dirigidos y las secuencias imprimen siempre una línea PASS/FAIL. Los aleatorios y exhaustivos imprimen solo los fallos y el avance; con `+VERBOSE` imprimen todo. La Sección 3.3.1 pide una línea por vector, pero son más de 40 000.
7. **TB, cobertura extra**: barrido exhaustivo para N ≤ 8; reset también durante RESTORE; prioridad de rst sobre start; reinicio hacia div0; back-to-back con div0; start mantenido con div0; SVA de protocolo adicionales.
8. **TB, conteo de SVA**: los fallos se cuentan con la función `sva_fail()`. Es un rodeo a un bug interno de Verilator 5.020 y no cambia el comportamiento en xsim.

## 5. Observaciones sobre el documento

- **O1.** En la Tabla 24, el término `!start` de `iter_en` y `rem_we` es redundante a nivel de sistema, porque `load` tiene prioridad en todos los registros (los mutantes M2 y M9 son equivalentes). Se dejó tal como está documentado. Solo el TB unitario de la FSM lo observa.
- **O2.** La Fig. 8 llama `is_zero` a la salida del detector de cero y la Tabla 23 la llama `divisor_zero`. En el RTL se usa `is_zero`.
- **O3.** La columna busy de T06 (64) no sigue la fórmula 2N + 2 − popcount(q_HW) = 65, porque en el caso con wrap-around la iteración 0 no restaura. Esto es coherente con que T06 sea "not checked", y el HW mide 64, igual que la tabla.

## 6. Trazabilidad requisito → módulo → prueba

| Req. | Módulo(s) | Prueba |
|---|---|---|
| FR-01 | alu, remainder_reg, quotient_reg, divisor_reg | T01–T05, T07–T13, T14 aleatorio/exhaustivo, SVA I4 |
| FR-02 | todos (parámetro N) | regresión con N = 4, 8 y 32 |
| FR-03 | control_fsm, datapath | traza de la Sec. 2.6 automatizada (N = 4), Fig. 10, `docs/wave_N4_fig10.png` |
| FR-04 | control_fsm (counter) | T16 (todo vector), SVA I7 |
| FR-05 | registros (load) | T17 (los operandos se aleatorizan tras cada start), T22 |
| FR-06 | registros (hold) | T18, SVA `a_hold` |
| FR-07 | control_fsm | T19 |
| FR-08 | control_fsm (zero_detect), quotient_reg | T15, SVA `a_start_z` |
| FR-09 | todos | T20, SVA `a_reset` |
| AR-04 / AR-05 | alu, control_fsm, remainder_reg | T06–T10, SVA I6, traza de la Sec. 2.6 |
| AR-06 / AR-07 / AR-08 / AR-09 | todos | revisión de código y lint (`verilator --lint-only -Wall`) |
