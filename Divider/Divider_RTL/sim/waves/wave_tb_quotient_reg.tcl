# Senales de tb_quotient_reg. Ventana: 50030-50110 ns (traza 7/2, instancia de 4 bits)
add_wave /tb_quotient_reg/clk /tb_quotient_reg/t_load /tb_quotient_reg/t_shift /tb_quotient_reg/t_bit
add_wave -radix bin /tb_quotient_reg/t_q
add_wave_divider "instancia W=32 (aleatoria)"
add_wave /tb_quotient_reg/rst /tb_quotient_reg/load /tb_quotient_reg/fill /tb_quotient_reg/shift_en /tb_quotient_reg/bit_in
add_wave -radix hex /tb_quotient_reg/q /tb_quotient_reg/exp_q
