# Senales de tb_divider_top (N=4), mismo orden que la Fig. 10. Ventana: 0-165 ns
add_wave /tb_divider_top/clk /tb_divider_top/rst /tb_divider_top/start
add_wave -radix unsigned /tb_divider_top/dividend /tb_divider_top/divisor
add_wave /tb_divider_top/dut/u_control_fsm/state
add_wave -radix unsigned /tb_divider_top/dut/u_control_fsm/cnt
add_wave /tb_divider_top/busy /tb_divider_top/done /tb_divider_top/div_by_zero
add_wave -radix bin /tb_divider_top/dut/quo_q /tb_divider_top/dut/div_q /tb_divider_top/dut/rem_q
add_wave -radix unsigned /tb_divider_top/quotient /tb_divider_top/remainder
