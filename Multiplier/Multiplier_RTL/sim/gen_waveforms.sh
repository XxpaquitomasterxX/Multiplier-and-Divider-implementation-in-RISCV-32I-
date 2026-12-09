#!/usr/bin/env bash
# =============================================================================
# gen_waveforms.sh - simulate every self-checking testbench of the multiplier
# with a VCD trace and draw the figures of the verification document.
# Usage (from the multiplier folder):  bash sim/gen_waveforms.sh
#   1. copies each tb/unit/tb_chk_*.sv to build_waves/ and adds, before the last
#      endmodule:  initial begin $dumpfile("<tb>.vcd"); $dumpvars(0, <tb>); end
#      (the RTL and the original testbenches are not modified)
#   2. compiles RTL (sim/rtl_files.f order) + that copy with Verilator --trace
#   3. runs it: the testbench compares against its reference model and prints
#      RESULT; the trace goes to build_waves/<tb>.vcd
#      tb_mult_top already has a $dumpfile under `ifdef DUMP_VCD: it is compiled
#      with -DDUMP_VCD (skips the 10 000 random operations of T03)
#   4-5. sim/wave_plot.py reads the VCDs and writes the PNGs to docs/waves/
# Same flow as divider/sim/gen_waveforms.sh.
# =============================================================================
set -u
cd "$(dirname "$0")/.."
OUT=build_waves
mkdir -p "$OUT" docs/waves

RTL=$(grep -v '^//' sim/rtl_files.f | xargs)
VFLAGS="--binary --timing --assert --trace -Wno-fatal -Wno-WIDTH -Wno-DECLFILENAME \
        -Wno-UNUSEDSIGNAL -Wno-PINCONNECTEMPTY -Wno-PINMISSING -Wno-MULTIDRIVEN \
        -Wno-TIMESCALEMOD -Wno-INITIALDLY"
FAIL=0

# gen <tb name> <tb source> [extra verilator args]
gen() {
  local name=$1 src=$2; shift 2
  local tb="$OUT/$name.sv"
  if grep -q 'DUMP_VCD' "$src"; then
    cp "$src" "$tb"                                # already has its own $dumpfile
  else
    local last
    last=$(grep -n '^[[:space:]]*endmodule' "$src" | tail -1 | cut -d: -f1)
    { head -n $((last - 1)) "$src"
      echo "    initial begin \$dumpfile(\"$name.vcd\"); \$dumpvars(0, $name); end"
      tail -n +"$last" "$src"; } > "$tb"
  fi
  rm -rf "$OUT/$name"
  if ! verilator $VFLAGS "$@" --top-module "$name" -Mdir "$OUT/$name" -o sim \
         $RTL "$tb" > "$OUT/$name.compile.log" 2>&1; then
    echo "COMPILE ERROR: $name (see $OUT/$name.compile.log)"; FAIL=1; return
  fi
  ( cd "$OUT/$name" && ./sim ) > "$OUT/$name.log" 2>&1
  mv -f "$OUT/$name/$name.vcd" "$OUT/$name.vcd"
  local res; res=$(grep -E "RESULT:" "$OUT/$name.log" | tail -1)
  [ "$res" = "RESULT: PASS" ] || FAIL=1
  echo "$(printf '%-26s' "$name") $res   ($(du -h "$OUT/$name.vcd" | cut -f1) VCD)"
}

gen tb_chk_ALU              tb/unit/tb_chk_ALU.sv
gen tb_chk_Contador         tb/unit/tb_chk_Contador.sv
gen tb_chk_Reg_Multiplicand tb/unit/tb_chk_Reg_Multiplicand.sv
gen tb_chk_Reg_Multiplier   tb/unit/tb_chk_Reg_Multiplier.sv
gen tb_chk_Reg_Product      tb/unit/tb_chk_Reg_Product.sv
gen tb_mult_top             tb/tb_mult_top.sv -DDUMP_VCD

python3 sim/wave_plot.py "$OUT" docs/waves || FAIL=1
[ $FAIL -eq 0 ] && echo "WAVEFORMS: OK" || echo "WAVEFORMS: FAIL"
exit $FAIL
