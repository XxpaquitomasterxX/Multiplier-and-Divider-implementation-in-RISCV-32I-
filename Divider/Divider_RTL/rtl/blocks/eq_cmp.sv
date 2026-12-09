`timescale 1ns/1ps
// =============================================================================
// eq_cmp.sv - Level 3 building block (Architecture Document v0.2, 4.4, Table 18)
// Equality comparator: eq = (a == b), built as XNOR per bit + AND reduction.
// Used by control_fsm for last = (cnt == N).
// =============================================================================
module eq_cmp #(
  parameter int W = 6
) (
  input  logic [W-1:0] a,
  input  logic [W-1:0] b,
  output logic         eq
);
  logic [W-1:0] bit_eq;

  assign bit_eq = ~(a ^ b);     // XNOR per bit
  assign eq     = &bit_eq;      // AND reduction
endmodule
