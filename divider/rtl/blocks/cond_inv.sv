`timescale 1ns/1ps
// =============================================================================
// cond_inv.sv - Level 3 building block (Architecture Document v0.2, 4.4, Table 18)
// Conditional inverter: y = d ^ {W{inv}} (one XOR gate per bit).
// Used by the ALU to form b_eff = b ^ {W{sub}}.
// =============================================================================
module cond_inv #(
  parameter int W = 8
) (
  input  logic         inv,
  input  logic [W-1:0] d,
  output logic [W-1:0] y
);
  assign y = d ^ {W{inv}};
endmodule
