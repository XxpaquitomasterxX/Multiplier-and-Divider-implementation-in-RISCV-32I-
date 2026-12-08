# GUI run of tb_mult_top: Fig. 3.3 registers during T01 (2 x 3, Fig. 3.6).
# The operation spans about 34 cycles (340 ns) after the start pulse.
log_wave -recursive *
add_wave /tb_mult_top/clk
add_wave /tb_mult_top/reset
add_wave /tb_mult_top/start
add_wave -radix unsigned /tb_mult_top/multiplicand_in
add_wave -radix unsigned /tb_mult_top/multiplier_in
add_wave /tb_mult_top/uut/state
add_wave -radix unsigned /tb_mult_top/uut/counter_q
add_wave /tb_mult_top/uut/bit_bajo
add_wave /tb_mult_top/uut/write_prod
add_wave /tb_mult_top/uut/shift_en
add_wave -radix bin /tb_mult_top/uut/multiplicand_q
add_wave -radix bin /tb_mult_top/uut/multiplier_q
add_wave -radix bin /tb_mult_top/uut/product_q
add_wave -radix unsigned /tb_mult_top/product_out
add_wave /tb_mult_top/ready
run 420ns
