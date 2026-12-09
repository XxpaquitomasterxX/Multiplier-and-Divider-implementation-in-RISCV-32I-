#!/usr/bin/env bash
# =============================================================================
# run_verilator.sh - full regression of the multiplier with Verilator >= 5.0
# Usage (from the Multiplier folder):  bash sim/run_verilator.sh [--vcd]
#   --vcd : extra short run that dumps build/tb_mult_top_wave/tb_mult_top.vcd
#           (all tests except the 10000 random ones) for plot_wave.py
# Same flow as divider/sim/run_verilator.sh. Reference flow: run_xsim.sh.
# =============================================================================
set -u
cd "$(dirname "$0")/.."
mkdir -p build
VCD=0; [ "${1:-}" = "--vcd" ] && VCD=1

RTL=$(grep -v '^//' sim/rtl_files.f | xargs)
VFLAGS="--binary --timing --assert -Wno-fatal -Wno-WIDTH -Wno-DECLFILENAME \
        -Wno-UNUSEDSIGNAL -Wno-PINCONNECTEMPTY -Wno-PINMISSING -Wno-MULTIDRIVEN \
        -Wno-TIMESCALEMOD -Wno-INITIALDLY"
FAIL=0

# run <name> <top> <tb file> <mode: check|stim> [extra verilator args]
#   check : self-checking TB, must print "RESULT: PASS"
#   stim  : stimulus-only TB (the original ones): must compile and reach $finish
run() {
  local name=$1 top=$2 tb=$3 mode=$4; shift 4
  rm -rf "build/$name"
  if ! verilator $VFLAGS "$@" --top-module "$top" -Mdir "build/$name" -o sim \
         $RTL "$tb" > "build/$name.compile.log" 2>&1; then
    echo "COMPILE ERROR: $name (see build/$name.compile.log)"; tail -20 "build/$name.compile.log"; FAIL=1; return
  fi
  ( cd "build/$name" && ./sim +verilator+error+limit+100000 ) > "build/$name.log" 2>&1
  local res
  if [ "$mode" = check_main ]; then
    local okc errc
    okc=$(grep -c "Multiplicacion correcta" "build/$name.log"); errc=$(grep -cE "ERROR|%Error" "build/$name.log")
    res="$okc correct, $errc errors"; [ "$errc" -eq 0 ] && [ "$okc" -gt 0 ] || FAIL=1
  elif [ "$mode" = check ]; then
    res=$(grep -E "RESULT:" "build/$name.log" | tail -1)
    [ "$res" = "RESULT: PASS" ] || FAIL=1
  else
    if grep -qE '\$finish|- S i m u l a t i o n' "build/$name.log" && ! grep -qE '%Error|%Fatal|ERROR' "build/$name.log"; then
      res="ran to \$finish (stimulus only, review waveforms)"
    else res="FAIL"; FAIL=1; fi
  fi
  echo "$(printf '%-26s' "$name") $res"
  grep -E "^NOTE" "build/$name.log" | sed 's/^/    /'
}

echo "== Self-checking unit tests (tb/unit) =="
run tb_chk_ALU              tb_chk_ALU              tb/unit/tb_chk_ALU.sv              check
run tb_chk_Contador         tb_chk_Contador         tb/unit/tb_chk_Contador.sv         check
run tb_chk_Reg_Multiplicand tb_chk_Reg_Multiplicand tb/unit/tb_chk_Reg_Multiplicand.sv check
run tb_chk_Reg_Multiplier   tb_chk_Reg_Multiplier   tb/unit/tb_chk_Reg_Multiplier.sv   check
run tb_chk_Reg_Product      tb_chk_Reg_Product      tb/unit/tb_chk_Reg_Product.sv      check
echo "== Level 1 (tb_mult_top) =="
run tb_mult_top tb_mult_top tb/tb_mult_top.sv check
if [ $VCD -eq 1 ]; then   # short extra run for waveforms (T03 skipped)
  run tb_mult_top_wave tb_mult_top tb/tb_mult_top.sv check --trace -DDUMP_VCD
fi
echo "== Original testbenches (tb/) =="
run tb_main              tb_main              tb/tb_main.sv              check_main
run tb_ALU               tb_ALU               tb/tb_ALU.sv               stim
run tb_Contador          tb_Contador          tb/tb_Contador.sv          stim
run tb_Reg_Multiplicand  tb_Reg_Multiplicand  tb/tb_Reg_Multiplicand.sv  stim
run tb_Reg_Multiplier    tb_Reg_Multiplier    tb/tb_Reg_Multiplier.sv    stim
run tb_Reg_Product       tb_Reg_Product       tb/tb_Reg_Product.sv       stim

echo
[ $FAIL -eq 0 ] && echo "REGRESSION: PASS" || echo "REGRESSION: FAIL"
exit $FAIL
