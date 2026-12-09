`timescale 1ns/1ps
// =============================================================================
// full_adder.sv - Level 4 leaf cell (Architecture Document v0.2, 4.5, Table 19)
// s = a ^ b ^ cin ; cout = (a & b) | (cin & (a ^ b)). Gate-level assignments.
// =============================================================================
module full_adder (
  input  logic a,
  input  logic b,
  input  logic cin,
  output logic s,
  output logic cout
);
  logic a_x_b;

  assign a_x_b = a ^ b;
  assign s     = a_x_b ^ cin;
  assign cout  = (a & b) | (cin & a_x_b);
endmodule
