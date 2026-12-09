# Senales de tb_divisor_reg. Ventana: 50030-50130 ns (traza 7/2, instancia de 8 bits)
add_wave /tb_divisor_reg/clk /tb_divisor_reg/t_rst /tb_divisor_reg/t_load /tb_divisor_reg/t_shift
add_wave -radix bin /tb_divisor_reg/t_q
add_wave_divider "instancia W=64 (aleatoria)"
add_wave /tb_divisor_reg/rst /tb_divisor_reg/load /tb_divisor_reg/shift_en
add_wave -radix hex /tb_divisor_reg/q /tb_divisor_reg/exp_q
