`timescale 1ns/1ps
// =============================================================================
// reg_en.sv - Level 3 building block (Architecture Document v0.2, 4.4, Table 18)
// W-bit register: q <- 0 on rst; q <- d when en; else hold.
// Built from W x dff_en (Level 4).
// =============================================================================
module reg_en #(
  parameter int W = 8
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         en,
  input  logic [W-1:0] d,
  output logic [W-1:0] q
);
  genvar i;
  generate
    for (i = 0; i < W; i++) begin : g_bit
      dff_en u_dff (
        .clk(clk),
        .rst(rst),
        .en (en),
        .d  (d[i]),
        .q  (q[i])
      );
    end
  endgenerate
endmodule
