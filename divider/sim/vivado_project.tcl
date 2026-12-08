# =============================================================================
# vivado_project.tcl - creates a simulation-only Vivado project.
# In the Vivado Tcl console:   source <path>/sim/vivado_project.tcl
# Then: Flow Navigator -> Run Simulation -> Run Behavioral Simulation.
# Change the generic N below (4, 8 or 32) to run the other configurations.
# =============================================================================
set root [file normalize [file join [file dirname [info script]] ..]]

create_project divider_sim [file join $root vivado] -force

# RTL in implementation/compile order (Architecture Document 4.9)
add_files -norecurse [glob [file join $root rtl leaf *.sv]]
add_files -norecurse [glob [file join $root rtl blocks *.sv]]
add_files -norecurse [glob [file join $root rtl *.sv]]
set_property top divider_top [current_fileset]

# Testbenches
add_files -fileset sim_1 -norecurse [file join $root tb tb_divider_top.sv]
add_files -fileset sim_1 -norecurse [glob [file join $root tb unit *.sv]]
set_property top tb_divider_top [get_filesets sim_1]
set_property generic {N=4} [get_filesets sim_1]
set_property -name {xsim.simulate.runtime}         -value {all}  -objects [get_filesets sim_1]
set_property -name {xsim.simulate.log_all_signals} -value {true} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
