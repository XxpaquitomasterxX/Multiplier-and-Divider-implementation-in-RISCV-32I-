#!/usr/bin/env bash
# =============================================================================
# gen_waveforms.sh - simula cada testbench con traza VCD y dibuja las formas de
# onda del documento "Verificacion por modulo del divisor: formas de onda".
# Uso (desde divider/):   bash sim/gen_waveforms.sh
# Requiere: Verilator >= 5.0, python3 con matplotlib.
# Salida:   build_waves/<tb>.log, build_waves/<tb>.vcd, docs/waves/*.png
#
# Los testbenches unitarios no tienen $dumpvars. En vez de editarlos, el script
# copia cada uno a build_waves/ y le agrega, justo antes del ultimo
# "endmodule", el bloque:
#     initial begin $dumpfile("<top>.vcd"); $dumpvars(0, <top>); end
# El RTL y los testbenches originales no se modifican.
# =============================================================================
set -u
cd "$(dirname "$0")/.."
OUT=build_waves
mkdir -p "$OUT" docs/waves
RTL=$(grep -v '^//' sim/rtl_files.f | xargs)
VFLAGS="--binary --timing --assert --trace -Wno-fatal -Wno-WIDTH -Wno-DECLFILENAME \
        -Wno-UNUSEDSIGNAL -Wno-PINCONNECTEMPTY -Wno-UNUSEDPARAM"
FAIL=0

sim() {   # sim <nombre> <top> <testbench> [args extra de verilator]
  local name=$1 top=$2 tb=$3; shift 3
  # 1) copia del testbench con el volcado VCD agregado
  awk -v top="$top" '{ line[NR] = $0 } /endmodule/ { last = NR }
       END { for (i = 1; i <= NR; i++) {
               if (i == last) printf "  initial begin $dumpfile(\"%s.vcd\"); $dumpvars(0, %s); end\n", top, top
               print line[i] } }' "$tb" > "$OUT/$name.sv"
  # 2) compilar RTL + testbench con trazas
  rm -rf "$OUT/obj_$name"
  if ! verilator $VFLAGS "$@" --top-module "$top" -Mdir "$OUT/obj_$name" -o sim \
         $RTL "$OUT/$name.sv" > "$OUT/$name.compile.log" 2>&1; then
    echo "ERROR DE COMPILACION: $name (ver $OUT/$name.compile.log)"; FAIL=1; return
  fi
  # 3) simular; el VCD queda en el directorio de trabajo del simulador
  ( cd "$OUT/obj_$name" && ./sim +verilator+error+limit+100000 > "../$name.log" 2>&1 \
      && mv "$top.vcd" "../$name.vcd" )
  echo "$(printf '%-16s' "$name") $(grep -E 'PASS$|FAIL$|RESULT:' "$OUT/$name.log" | tail -1)"
  grep -qE "FAIL$|RESULT: FAIL|%Error|%Fatal" "$OUT/$name.log" && FAIL=1
}

sim leaf   tb_leaf_cells    tb/unit/tb_leaf_cells.sv
sim blocks tb_blocks        tb/unit/tb_blocks.sv
sim divreg tb_divisor_reg   tb/unit/tb_divisor_reg.sv
sim remreg tb_remainder_reg tb/unit/tb_remainder_reg.sv
sim quoreg tb_quotient_reg  tb/unit/tb_quotient_reg.sv
sim alu    tb_alu           tb/unit/tb_alu.sv
sim fsm    tb_control_fsm   tb/unit/tb_control_fsm.sv -GN=4
# nivel 1 con pocos aleatorios: la figura solo usa los primeros 165 ns
sim top    tb_divider_top   tb/tb_divider_top.sv      -GN=4 -GNUM_RANDOM=20

# 4) dibujar las ventanas de tiempo de cada figura a partir de los VCD
python3 sim/wave_plot.py "$OUT" docs/waves || FAIL=1
[ $FAIL -eq 0 ] && echo "FORMAS DE ONDA: OK" || echo "FORMAS DE ONDA: hubo errores"
exit $FAIL
