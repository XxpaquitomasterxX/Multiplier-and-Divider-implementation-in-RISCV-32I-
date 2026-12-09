`timescale 1ns/1ps
// =============================================================================
// alu.sv - Level 2 (Architecture Document v0.2, 4.3.4, Table 16, Fig. 7)
// Combinational 2N-bit adder/subtractor of Fig. 3.8.
//   b_eff = b ^ {W{sub}}               // cond_inv
//   {cout, y} = a + b_eff + sub        // adder, carry-in = sub
// sub = 1: y = a - b (RUN, trial subtraction); sub = 0: y = a + b (RESTORE).
// y[W-1] is the sign bit used as neg (DD-08); cout is not used at the top.
// =============================================================================
module alu #(
  parameter int W = 64                  // 2N
) (
  input  logic [W-1:0] a,               // Remainder register (rem_q)
  input  logic [W-1:0] b,               // Divisor register (div_q)
  input  logic         sub,             // 1: a - b ; 0: a + b  (alu_sub)
  output logic [W-1:0] y,
  output logic         cout
);
  logic [W-1:0] b_eff;

  cond_inv #(.W(W)) u_cond_inv (
    .inv(sub),
    .d  (b),
    .y  (b_eff)
  );

  adder #(.W(W)) u_adder (
    .a   (a),
    .b   (b_eff),
    .cin (sub),
    .s   (y),
    .cout(cout)
  );
endmodule
