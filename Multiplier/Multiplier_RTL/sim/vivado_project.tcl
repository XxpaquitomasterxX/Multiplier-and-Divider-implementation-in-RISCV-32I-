# =============================================================================
# vivado_project.tcl - creates a simulation-only Vivado project for the multiplier.
# In the Vivado Tcl console:   source <path>/Multiplier/sim/vivado_project.tcl
# Then: Flow Navigator -> Run Simulation -> Run Behavioral Simulation.
# To simulate another testbench: right-click it in "Simulation Sources" ->
# "Set as Top" (tb_chk_* = unit tests, tb_* = original stimulus testbenches).
# =============================================================================
set root [file normalize [file join [file dirname [info script]] ..]]

create_project multiplier_sim [file join $root vivado] -force

add_files -norecurse [glob [file join $root rtl *.sv]]
set_property top main [current_fileset]

add_files -fileset sim_1 -norecurse [glob [file join $root tb *.sv]]
add_files -fileset sim_1 -norecurse [glob [file join $root tb unit *.sv]]
set_property top tb_mult_top [get_filesets sim_1]
set_property -name {xsim.simulate.runtime}         -value {all}  -objects [get_filesets sim_1]
set_property -name {xsim.simulate.log_all_signals} -value {true} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
