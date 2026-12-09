# =============================================================================
# vivado_unit_sims.tcl - un conjunto de simulacion (simset) por testbench,
# dentro del proyecto de Vivado que ya esta abierto. No crea proyectos nuevos.
#
# Uso, en la consola Tcl de Vivado con el proyecto del divisor abierto:
#   source <ruta>/divider/sim/vivado_unit_sims.tcl
# Luego, en Sources > Simulation Sources, clic derecho sobre el simset
# (sim_leaf_cells, sim_blocks, ...) > "Make Active", y
# Flow Navigator > Run Simulation > Run Behavioral Simulation.
# Cuando termine, cargar las senales de ese modulo con:
#   source <ruta>/divider/sim/waves/wave_<testbench>.tcl
# =============================================================================
set root [file normalize [file join [file dirname [info script]] ..]]

# Si el RTL no esta en sources_1 (proyecto creado a mano), se agrega.
if {[llength [get_files -quiet -of_objects [get_filesets sources_1] *divider_top.sv]] == 0} {
  add_files -fileset sources_1 -norecurse [glob [file join $root rtl leaf *.sv]]
  add_files -fileset sources_1 -norecurse [glob [file join $root rtl blocks *.sv]]
  add_files -fileset sources_1 -norecurse [glob [file join $root rtl *.sv]]
  set_property top divider_top [get_filesets sources_1]
  update_compile_order -fileset sources_1
}

#   simset              top               archivo                         generic
set sims {
  sim_leaf_cells      tb_leaf_cells     tb/unit/tb_leaf_cells.sv        {}
  sim_blocks          tb_blocks         tb/unit/tb_blocks.sv            {}
  sim_divisor_reg     tb_divisor_reg    tb/unit/tb_divisor_reg.sv       {}
  sim_remainder_reg   tb_remainder_reg  tb/unit/tb_remainder_reg.sv     {}
  sim_quotient_reg    tb_quotient_reg   tb/unit/tb_quotient_reg.sv      {}
  sim_alu             tb_alu            tb/unit/tb_alu.sv               {}
  sim_control_fsm     tb_control_fsm    tb/unit/tb_control_fsm.sv       {N=4}
  sim_divider_top     tb_divider_top    tb/tb_divider_top.sv            {N=4}
}

foreach {ss top f gen} $sims {
  if {[llength [get_filesets -quiet $ss]] == 0} {
    create_fileset -simset $ss
  }
  set fs   [get_filesets $ss]
  set path [file join $root $f]
  set_property SOURCE_SET sources_1 $fs
  if {[llength [get_files -quiet -of_objects $fs $path]] == 0} {
    add_files -fileset $fs -norecurse $path
  }
  set_property top $top $fs
  set_property top_lib xil_defaultlib $fs
  if {$gen ne ""} { set_property generic $gen $fs }
  # correr hasta $finish y guardar todas las senales en la base de ondas
  set_property -name {xsim.simulate.runtime}         -value {all}  -objects $fs
  set_property -name {xsim.simulate.log_all_signals} -value {true} -objects $fs
  update_compile_order -fileset $fs
  puts "simset $ss -> top $top"
}
puts "Listo. Activa un simset (Make Active) y corre Run Behavioral Simulation."
