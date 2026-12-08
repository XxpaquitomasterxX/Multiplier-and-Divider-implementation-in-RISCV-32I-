#!/usr/bin/env bash
# =============================================================================
# run_xsim.sh - regression of the multiplier with Vivado xsim
# Usage (from the Multiplier folder, with Vivado's settings64.sh sourced):
#   bash sim/run_xsim.sh          # every testbench, batch mode
#   bash sim/run_xsim.sh gui      # tb_mult_top in the xsim GUI (Fig. 3.6 view)
# Waveforms: every run logs all signals (log_wave -recursive *) to
#   xsim_build/<snapshot>.wdb, which can be opened later with xsim -gui.
# =============================================================================
set -u
cd "$(dirname "$0")/.."
mkdir -p xsim_build
cd xsim_build

RTL=$(grep -v '^//' ../sim/rtl_files.f | sed 's|^|../|' | xargs)

xvlog -sv $RTL ../tb/*.sv ../tb/unit/*.sv > xvlog.log 2>&1 \
  || { echo "xvlog failed, see xsim_build/xvlog.log"; tail -20 xvlog.log; exit 1; }

run() {   # run <top>
  local top=$1
  xelab $top -s $top --debug typical > "$top.elab.log" 2>&1 \
    || { echo "xelab failed for $top"; tail -20 "$top.elab.log"; return; }
  xsim $top -tclbatch ../sim/xsim_batch.tcl -wdb "$top.wdb" -log "$top.log" > /dev/null 2>&1
  local res
  res=$(grep -E 'RESULT:' "$top.log" | tail -1)
  [ -z "$res" ] && res=$(grep -cE 'Multiplicacion correcta' "$top.log" | sed 's/$/ correct (tb_main)/')
  [ "$res" = "0 correct (tb_main)" ] && res="ran (stimulus only, review waveforms)"
  echo "$(printf '%-26s' "$top") $res"
  grep -E '^NOTE' "$top.log" | sed 's/^/    /'
}

if [ "${1:-}" = "gui" ]; then
  xelab tb_mult_top -s tb_mult_top_gui --debug typical > gui.elab.log 2>&1
  xsim tb_mult_top_gui -gui -tclbatch ../sim/xsim_gui.tcl
  exit 0
fi

for t in tb_chk_ALU tb_chk_Contador tb_chk_Reg_Multiplicand tb_chk_Reg_Multiplier \
         tb_chk_Reg_Product tb_mult_top tb_main tb_ALU tb_Contador \
         tb_Reg_Multiplicand tb_Reg_Multiplier tb_Reg_Product; do
  run $t
done
