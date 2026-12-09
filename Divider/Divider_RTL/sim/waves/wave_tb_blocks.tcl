# Senales de tb_blocks. Ventanas: 332-348 ns (combinacionales W=4), 21280-21560 ns (counter)
add_wave_divider "entradas W=4"
add_wave -radix bin /tb_blocks/s_a /tb_blocks/s_b
add_wave /tb_blocks/s_sel /tb_blocks/s_inv /tb_blocks/s_cin /tb_blocks/s_sin
add_wave_divider "salidas W=4"
add_wave -radix bin /tb_blocks/mux_y /tb_blocks/shr_y /tb_blocks/shl_y /tb_blocks/inv_y /tb_blocks/add_s
add_wave /tb_blocks/add_co /tb_blocks/eq_y /tb_blocks/z_y
add_wave_divider "counter W=3"
add_wave /tb_blocks/clk /tb_blocks/c_rst /tb_blocks/c_clr /tb_blocks/c_en
add_wave -radix unsigned /tb_blocks/c_q /tb_blocks/c_exp
