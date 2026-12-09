`timescale 1ns/1ps
// =============================================================================
// shl1.sv - Level 3 building block (Architecture Document v0.2, 4.4, Table 18)
// Shift left by one with serial input at the LSB: y = {d[W-2:0], s_in}.
// Wiring only (used by quotient_reg).
// =============================================================================
module shl1 #(
  parameter int W = 8
) (
  input  logic [W-1:0] d,
  input  logic         s_in,
  output logic [W-1:0] y
);
  assign y = {d[W-2:0], s_in};
endmodule
