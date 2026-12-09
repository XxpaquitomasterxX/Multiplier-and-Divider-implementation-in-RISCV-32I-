`timescale 1ns/1ps
// =============================================================================
// zero_detect.sv - Level 3 building block (Architecture Document v0.2, 4.4)
// z = ~|d (NOR reduction). Used by control_fsm for divisor_zero (FR-08).
// =============================================================================
module zero_detect #(
  parameter int W = 32
) (
  input  logic [W-1:0] d,
  output logic         z
);
  assign z = ~|d;
endmodule
