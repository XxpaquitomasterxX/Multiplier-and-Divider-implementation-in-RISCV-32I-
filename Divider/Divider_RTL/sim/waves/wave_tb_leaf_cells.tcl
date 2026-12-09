# Senales de tb_leaf_cells. Ventanas: 0-16 ns (full_adder, mux2_bit), 20-240 ns (dff_en)
add_wave_divider "full_adder"
add_wave /tb_leaf_cells/fa_a /tb_leaf_cells/fa_b /tb_leaf_cells/fa_cin /tb_leaf_cells/fa_s /tb_leaf_cells/fa_cout
add_wave_divider "mux2_bit"
add_wave /tb_leaf_cells/mx_sel /tb_leaf_cells/mx_d0 /tb_leaf_cells/mx_d1 /tb_leaf_cells/mx_y
add_wave_divider "dff_en"
add_wave /tb_leaf_cells/clk /tb_leaf_cells/ff_rst /tb_leaf_cells/ff_en /tb_leaf_cells/ff_d /tb_leaf_cells/ff_q /tb_leaf_cells/ff_exp
