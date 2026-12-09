`timescale 1ns/1ps
// =============================================================================
// adder.sv - Level 3 building block (Architecture Document v0.2, 4.4, Table 18)
// W-bit ripple-carry adder: {cout, s} = a + b + cin.
// Built from W x full_adder (Level 4) chained through c[i] -> c[i+1] (DD-13).
// No '+' operator on signals (AR-09); the only arithmetic here is on genvar
// indices, evaluated at elaboration time.
// =============================================================================
module adder #(
  parameter int W = 8
) (
  input  logic [W-1:0] a,
  input  logic [W-1:0] b,
  input  logic         cin,
  output logic [W-1:0] s,
  output logic         cout
);
  logic [W:0] c;          // carry chain: c[0] = cin, c[W] = cout

  assign c[0] = cin;

  genvar i;
  generate
    for (i = 0; i < W; i++) begin : g_fa
      full_adder u_fa (
        .a   (a[i]),
        .b   (b[i]),
        .cin (c[i]),
        .s   (s[i]),
        .cout(c[i+1])
      );
    end
  endgenerate

  assign cout = c[W];
endmodule
