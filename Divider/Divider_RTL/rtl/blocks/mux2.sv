`timescale 1ns/1ps
// =============================================================================
// mux2.sv - Level 3 building block (Architecture Document v0.2, 4.4, Table 18)
// y = sel ? d1 : d0. Built from W x mux2_bit (Level 4).
// =============================================================================
module mux2 #(
  parameter int W = 8
) (
  input  logic         sel,
  input  logic [W-1:0] d0,
  input  logic [W-1:0] d1,
  output logic [W-1:0] y
);
  genvar i;
  generate
    for (i = 0; i < W; i++) begin : g_bit
      mux2_bit u_mux (
        .sel(sel),
        .d0 (d0[i]),
        .d1 (d1[i]),
        .y  (y[i])
      );
    end
  endgenerate
endmodule
