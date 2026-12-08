# GUI run of tb_divider_top: the signals of Figure 10 in the same order,
# then run the first 200 ns (Section 2.6 trace and 5 / 0 when N = 4).
log_wave -recursive *
add_wave /tb_divider_top/clk
add_wave /tb_divider_top/rst
add_wave /tb_divider_top/start
add_wave -radix unsigned /tb_divider_top/dividend
add_wave -radix unsigned /tb_divider_top/divisor
add_wave /tb_divider_top/dut/u_control_fsm/state
add_wave -radix unsigned /tb_divider_top/dut/u_control_fsm/cnt
add_wave /tb_divider_top/busy
add_wave /tb_divider_top/done
add_wave /tb_divider_top/div_by_zero
add_wave -radix unsigned /tb_divider_top/quotient
add_wave -radix unsigned /tb_divider_top/remainder
add_wave -radix bin /tb_divider_top/dut/quo_q
add_wave -radix bin /tb_divider_top/dut/div_q
add_wave -radix bin /tb_divider_top/dut/rem_q
add_wave -radix bin /tb_divider_top/dut/alu_y
add_wave /tb_divider_top/dut/neg
run 200ns
