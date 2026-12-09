#!/usr/bin/env bash
# =============================================================================
# run_xsim.sh - regression with Vivado xsim (reference simulator, DD-14)
# Usage (from the project root, with Vivado's settings64.sh sourced):
#   bash sim/run_xsim.sh            # all unit tests + tb_divider_top N = 4, 8, 32
#   bash sim/run_xsim.sh gui 4      # tb_divider_top with N = 4 in the xsim GUI
# Waveforms: every run logs all signals (log_wave -recursive *) to
#   xsim_build/<snapshot>.wdb, which can be opened later with xsim -gui.
# =============================================================================
set -u
cd "$(dirname "$0")/.."
mkdir -p xsim_build
cd xsim_build

RTL=$(grep -v '^//' ../sim/rtl_files.f | sed 's|^|../|' | xargs)

compile() {
  xvlog -sv $RTL ../tb/tb_divider_top.sv ../tb/unit/*.sv > xvlog.log 2>&1 \
    || { echo "xvlog failed, see xsim_build/xvlog.log"; tail -20 xvlog.log; exit 1; }
}

run() {   # run <top> <snapshot> [generic]
  local top=$1 snap=$2 gen=${3:-}
  local gopt=""; [ -n "$gen" ] && gopt="-generic_top $gen"
  xelab $top $gopt -s $snap --debug typical > "$snap.elab.log" 2>&1 \
    || { echo "xelab failed for $snap"; tail -20 "$snap.elab.log"; return; }
  xsim $snap -tclbatch ../sim/xsim_batch.tcl -wdb "$snap.wdb" -log "$snap.log" > /dev/null 2>&1
  echo "$(printf '%-22s' "$snap") $(grep -E 'PASS$|FAIL$|RESULT:' "$snap.log" | tail -1)"
}

compile

if [ "${1:-}" = "gui" ]; then
  n=${2:-4}
  xelab tb_divider_top -generic_top "N=$n" -s tb_top_gui --debug typical > gui.elab.log 2>&1
  xsim tb_top_gui -gui -tclbatch ../sim/xsim_gui.tcl
  exit 0
fi

run tb_leaf_cells    tb_leaf_cells
run tb_blocks        tb_blocks
run tb_divisor_reg   tb_divisor_reg
run tb_remainder_reg tb_remainder_reg
run tb_quotient_reg  tb_quotient_reg
run tb_alu           tb_alu
run tb_control_fsm   tb_control_fsm_N4  "N=4"
run tb_control_fsm   tb_control_fsm_N32 "N=32"
run tb_divider_top   tb_divider_top_N4  "N=4"
run tb_divider_top   tb_divider_top_N8  "N=8"
run tb_divider_top   tb_divider_top_N32 "N=32"
