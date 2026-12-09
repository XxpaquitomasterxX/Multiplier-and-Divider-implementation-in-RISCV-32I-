#!/usr/bin/env bash
# =============================================================================
# run_verilator.sh - full regression with Verilator >= 5.0 (--timing, SVA)
# Usage (from the project root):  bash sim/run_verilator.sh [--vcd]
#   --vcd : also dump tb_divider_top.vcd for N = 4 (waveform review, VR-04)
# The reference flow of the document is Vivado xsim (DD-14): see run_xsim.sh.
# =============================================================================
set -u
cd "$(dirname "$0")/.."
mkdir -p build
VCD=0; [ "${1:-}" = "--vcd" ] && VCD=1

RTL=$(grep -v '^//' sim/rtl_files.f | xargs)
VFLAGS="--binary --timing --assert -Wno-fatal -Wno-WIDTH -Wno-DECLFILENAME \
        -Wno-UNUSEDSIGNAL -Wno-PINCONNECTEMPTY -Wno-UNUSEDPARAM"
FAIL=0

run() {   # run <name> <top> <tb file> [extra verilator args]
  local name=$1 top=$2 tb=$3; shift 3
  rm -rf "build/$name"
  if ! verilator $VFLAGS "$@" --top-module "$top" -Mdir "build/$name" -o sim \
         $RTL "$tb" > "build/$name.compile.log" 2>&1; then
    echo "COMPILE ERROR: $name (see build/$name.compile.log)"; tail -20 "build/$name.compile.log"; FAIL=1; return
  fi
  # keep running after an SVA $error so the summary is printed
  ( cd "build/$name" && ./sim +verilator+error+limit+100000 ) > "build/$name.log" 2>&1
  local res
  res=$(grep -E "PASS$|FAIL$|RESULT:" "build/$name.log" | tail -1)
  echo "$(printf '%-24s' "$name") $res"
  grep -qE "FAIL$|RESULT: FAIL|%Error|%Fatal" "build/$name.log" && FAIL=1
}

echo "== Level 4 / 3 =="
run tb_leaf_cells   tb_leaf_cells   tb/unit/tb_leaf_cells.sv
run tb_blocks       tb_blocks       tb/unit/tb_blocks.sv
echo "== Level 2 =="
run tb_divisor_reg  tb_divisor_reg  tb/unit/tb_divisor_reg.sv
run tb_remainder_reg tb_remainder_reg tb/unit/tb_remainder_reg.sv
run tb_quotient_reg tb_quotient_reg tb/unit/tb_quotient_reg.sv
run tb_alu          tb_alu          tb/unit/tb_alu.sv
run tb_control_fsm_N4  tb_control_fsm tb/unit/tb_control_fsm.sv -GN=4
run tb_control_fsm_N32 tb_control_fsm tb/unit/tb_control_fsm.sv -GN=32
echo "== Level 1 (tb_divider_top, 3.3.1) =="
if [ $VCD -eq 1 ]; then
  run tb_divider_top_N4 tb_divider_top tb/tb_divider_top.sv -GN=4 --trace -DDUMP_VCD
else
  run tb_divider_top_N4 tb_divider_top tb/tb_divider_top.sv -GN=4
fi
run tb_divider_top_N8  tb_divider_top tb/tb_divider_top.sv -GN=8
run tb_divider_top_N32 tb_divider_top tb/tb_divider_top.sv -GN=32

echo
[ $FAIL -eq 0 ] && echo "REGRESSION: PASS" || echo "REGRESSION: FAIL"
exit $FAIL
