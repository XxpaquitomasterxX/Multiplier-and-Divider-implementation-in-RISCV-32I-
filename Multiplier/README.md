# Multiplicador secuencial de 32 bits: RTL en SystemVerilog

Proyecto Corto 2, parte del multiplicador. Es el hardware de la **primera versión** de Patterson & Hennessy, *COD RISC-V 2nd ed.*, Cap. 3:
- Fig. 3.3: Multiplicand de 64 bits con desplazamiento a la izquierda, ALU de 64 bits, Product de 64 bits y Multiplier de 32 bits con desplazamiento a la derecha.
- Fig. 3.4: el algoritmo.

El RTL es de la compañera. No se modificó nada: esta carpeta agrega la verificación.

## 1. Estructura

```
rtl/           ALU, Contador, Reg_Multiplicand, Reg_Multiplier, Reg_Product, main (top)
tb/            tb_mult_top.sv                  testbench autoverificado de nivel superior (nuevo)
               tb_main, tb_ALU, tb_Contador,   testbenches originales (estímulos para ver ondas;
               tb_Reg_*                        tb_main revisa 5 productos)
tb/unit/       tb_chk_ALU, tb_chk_Contador, tb_chk_Reg_Multiplicand,
               tb_chk_Reg_Multiplier, tb_chk_Reg_Product   (autoverificados, uno por módulo)
sim/           rtl_files.f (orden de compilación), run_xsim.sh, xsim_batch.tcl, xsim_gui.tcl,
               vivado_project.tcl, run_verilator.sh, plot_wave.py
docs/waves/    fig01..fig14 (figuras del documento de verificación, sim/gen_waveforms.sh)
docs/          wave_2x3_fig3_6.png  (primeras iteraciones de 2 × 3, comparable con la Fig. 3.6)
               wave_2x3_full.png    (operación completa: LOAD + 32 iteraciones)
```

## 2. Cómo simular

**Vivado xsim.** Hay dos opciones:
- **Interfaz gráfica:** en la consola Tcl de Vivado, ejecutar `source sim/vivado_project.tcl` y luego *Run Behavioral Simulation*.
  - El top de simulación es `tb_mult_top`.
  - Para correr otro testbench: clic derecho sobre él → *Set as Top*.
- **Batch:** con `settings64.sh` cargado, ejecutar:
  - `bash sim/run_xsim.sh` para correr todos los testbenches;
  - `bash sim/run_xsim.sh gui` para abrir la GUI con los registros de la Fig. 3.3 durante 2 × 3.

**Verilator ≥ 5.0:** `bash sim/run_verilator.sh [--vcd]`.
- `--vcd` agrega una corrida corta que genera el VCD; después se grafica con `python3 sim/plot_wave.py build/tb_mult_top_wave/tb_mult_top.vcd docs/`.

**Formas de onda del documento de verificación:** `bash sim/gen_waveforms.sh`.
- Copia cada testbench autoverificado a `build_waves/` con `$dumpfile/$dumpvars`, lo simula con Verilator `--trace` y dibuja las 14 figuras en `docs/waves/` con `sim/wave_plot.py` (lector de VCD en `sim/vcd.py`).
- Cada testbench unitario empieza con una parte determinista que reproduce su columna de la Fig. 3.6 (2 × 3); el modelo de referencia se llama `exp_*` para que aparezca junto a la salida del módulo.

## 3. Verificación independiente

Los testbenches nuevos se escribieron a partir del enunciado y del libro, no del RTL. Cada valor esperado sale de:

| Qué se compara | Fuente |
|---|---|
| producto | modelo de referencia `{32'b0,a} * {32'b0,b}` (sin signo, 64 bits) |
| cada iteración, ciclo a ciclo | Fig. 3.4: 1. probar Multiplier0 → 1a. Product += Multiplicand → 2. Multiplicand <<= 1 → 3. Multiplier >>= 1 |
| número de repeticiones | exactamente 32 por operación (Fig. 3.4, "32nd repetition?") |
| valores iniciales | leyenda de la Fig. 3.3: multiplicando en la mitad derecha y producto en 0 |
| valores finales | Multiplier = 0 y Multiplicand = a·2³² tras 32 desplazamientos |
| traza de 2 × 3 | Fig. 3.6 (iteraciones 0–4, extendidas a 32/64 bits) |
| módulos | comportamiento de cada bloque de la Fig. 3.3 (registro con shift, ALU, contador) |

**Pruebas de `tb_mult_top`:**
- T01: Fig. 3.6.
- T02: casos límite: 0, máximo, 2^31 × 2^31, patrones AAAA/5555, y máximo × 2^k en ambos sentidos.
- T03: 10 000 operaciones aleatorias, con operandos angostos mezclados.
- T04: operaciones seguidas.
- T05: el resultado se mantiene mientras espera en DONE.
- T06: reset a mitad de una operación.
- T07: un `start` mientras está ocupado se ignora.
- Además, en cada ciclo de iteración un scoreboard compara los tres registros contra la Fig. 3.4.

Señales internas que se leen: `multiplicand_q`, `multiplier_q`, `product_q` (los registros de la Fig. 3.3), y `load_regs` y `shift_en` (para saber cuándo hay carga o iteración).

**¿Los testbenches detectan errores de verdad?** Se metieron 12 errores a propósito, uno por cada copia del RTL, y se detectaron los 12:

| # | Error inyectado | Lo detecta |
|---|---|---|
| M01 | ALU: suma → XOR | tb_chk_ALU, tb_mult_top |
| M02 | Contador: `finished` en 30 (31 repeticiones) | tb_chk_Contador, tb_mult_top |
| M03 | Contador: no satura en 31 | tb_chk_Contador |
| M04 | Multiplicand: el shift mete 1 | tb_chk_Reg_Multiplicand, tb_mult_top |
| M05 | Multiplier: shift aritmético | tb_chk_Reg_Multiplier, tb_mult_top |
| M06 | Multiplier: `bit_bajo` = Q[1] | tb_chk_Reg_Multiplier, tb_mult_top |
| M07 | Product: pierde el bit 0 al escribir | tb_chk_Reg_Product, tb_mult_top |
| M08 | main: el producto no se limpia en LOAD | tb_mult_top |
| M09 | main: suma aunque Multiplier0 = 0 | tb_mult_top |
| M10 | main: multiplicando en la mitad izquierda | tb_mult_top |
| M11 | main: `ready` un ciclo antes | tb_mult_top |
| M12 | main: DONE vuelve a IDLE (no sostiene el resultado) | tb_mult_top |

M03 solo lo ve el testbench unitario. Es lo esperado: la FSM sale de RUN cuando el contador llega a 31, así que la saturación no se nota desde afuera.

## 4. Resultados (Verilator 5.020; repetidos con Icarus Verilog 12)

```
tb_chk_ALU                 RESULT: PASS   (6 011 comprobaciones)
tb_chk_Contador            RESULT: PASS   (2 055 comprobaciones)
tb_chk_Reg_Multiplicand    RESULT: PASS   (3 050 comprobaciones)
tb_chk_Reg_Multiplier      RESULT: PASS   (3 050 comprobaciones)
tb_chk_Reg_Product         RESULT: PASS   (3 017 comprobaciones)
tb_mult_top                RESULT: PASS   (10 079 operaciones, 322 632 iteraciones revisadas, 0 errores, latencia 34 ciclos)
tb_main                    5 correct, 0 errors
tb_ALU / tb_Contador / tb_Reg_*   corren hasta $finish (solo estímulos)
REGRESSION: PASS
```

**Latencia:** `ready` sube 34 ciclos después del flanco que ve `start`. Son 1 ciclo IDLE→LOAD, 1 de carga y 32 iteraciones, y no depende de los datos.

## 5. Protocolo de la interfaz (el enunciado no lo fija)

`tb_mult_top` supone que:
- `start` es un pulso de un ciclo;
- los operandos se mantienen estables hasta que suba `ready`.

Fuera de ese protocolo, el testbench reporta dos **NOTAS**, que no cuentan como errores:

- **P1. Los operandos se leen un ciclo después de `start`.** Los registros se cargan al final del estado LOAD. Si las entradas cambian justo después del pulso, el resultado sale con los valores nuevos: 6 × 7 dio 10 000 porque las entradas pasaron a 100 × 100.
  - *Opciones:* cargar los registros en la misma transición en que se ve `start`, o dejar escrito que las entradas deben quedarse estables.
- **P2. Con `start` en alto, la máquina vuelve a arrancar desde DONE.** En ese caso `ready` dura un solo ciclo por resultado.
  - *Opción:* que DONE espere a que `start` baje.

**Otra observación:** el reset del contador es `reset || load_regs`, una señal combinacional que entra a un reset asíncrono. En simulación funciona, pero en hardware conviene un clear síncrono para evitar glitches.

## 6. Pendiente

Los scripts de xsim y Vivado (`run_xsim.sh`, `vivado_project.tcl`, `xsim_*.tcl`) siguen el mismo esquema que los del divisor, pero no se probaron aquí porque no hay Vivado. Los testbenches usan solo SystemVerilog-2012 estándar y compilan sin errores en Verilator e Icarus. Conviene correrlos una vez en Vivado para confirmarlo.
