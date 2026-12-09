`timescale 1ns/1ps
// =============================================================================
// shr1.sv - Level 3 building block (Architecture Document v0.2, 4.4, Table 18)
// Logical shift right by one, 0 inserted at the MSB: y = {1'b0, d[W-1:1]}.
// Wiring only (used by divisor_reg).
// =============================================================================
module shr1 #(
  parameter int W = 8
) (
  input  logic [W-1:0] d,
  output logic [W-1:0] y
);
  assign y = {1'b0, d[W-1:1]};
endmodule
