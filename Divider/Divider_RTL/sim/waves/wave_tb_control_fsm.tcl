# Senales de tb_control_fsm (N=4). Buscar una operacion: start=1 con divisor != 0
# hasta que done sube (con Verilator: 1260-1400 ns; en xsim los valores aleatorios cambian).
add_wave /tb_control_fsm/clk /tb_control_fsm/rst /tb_control_fsm/start
add_wave -radix unsigned /tb_control_fsm/divisor
add_wave /tb_control_fsm/neg
add_wave /tb_control_fsm/dut/state /tb_control_fsm/m_state
add_wave -radix unsigned /tb_control_fsm/dut/cnt
add_wave_divider "salidas de control"
add_wave /tb_control_fsm/load /tb_control_fsm/q_fill /tb_control_fsm/iter_en /tb_control_fsm/rem_we /tb_control_fsm/alu_sub /tb_control_fsm/q_bit
add_wave_divider "estado"
add_wave /tb_control_fsm/busy /tb_control_fsm/done /tb_control_fsm/div_by_zero
