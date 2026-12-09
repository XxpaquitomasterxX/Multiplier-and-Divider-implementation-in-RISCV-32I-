# Senales de tb_alu. Ventanas: 51212-51218 ns (exhaustivo W=8), 181072-181075 ns (traza 7/2)
add_wave_divider "ALU W=8"
add_wave -radix unsigned /tb_alu/sa /tb_alu/sb
add_wave /tb_alu/ssub
add_wave -radix unsigned /tb_alu/sy
add_wave /tb_alu/sco
add_wave_divider "ALU W=64"
add_wave -radix hex /tb_alu/la /tb_alu/lb
add_wave /tb_alu/lsub
add_wave -radix hex /tb_alu/ly
add_wave /tb_alu/lco
