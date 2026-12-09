`timescale 1ns/1ps
// =============================================================================
// counter.sv - Level 3 building block (Architecture Document v0.2, 4.4, 5.6)
// W-bit up counter: q <- 0 on rst or clr; q <- q + 1 when en; else hold.
// clr has priority over en (load clears the counter, Table 23).
// Structure (DD-13): adder #(W) with b = 0, cin = 1 as incrementer,
//   mux2 #(W) selecting 0 when clr, reg_en #(W) with en = clr | en.
// =============================================================================
module counter #(
  parameter int W = 6
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         clr,
  input  logic         en,
  output logic [W-1:0] q
);
  logic [W-1:0] q_inc;    // q + 1
  logic [W-1:0] q_next;   // clr ? 0 : q + 1

  adder #(.W(W)) u_inc (
    .a   (q),
    .b   ({W{1'b0}}),
    .cin (1'b1),
    .s   (q_inc),
    .cout()                // wrap-around never reached: cnt <= N + 1 (I5)
  );

  mux2 #(.W(W)) u_clr_mux (
    .sel(clr),
    .d0 (q_inc),
    .d1 ({W{1'b0}}),
    .y  (q_next)
  );

  reg_en #(.W(W)) u_reg (
    .clk(clk),
    .rst(rst),
    .en (clr | en),
    .d  (q_next),
    .q  (q)
  );
endmodule
