`timescale 1ns/1ps
// =============================================================================
// mux2_bit.sv - Level 4 leaf cell (Architecture Document v0.2, 4.5, Table 19)
// y = (sel & d1) | (~sel & d0)
// =============================================================================
module mux2_bit (
  input  logic sel,
  input  logic d0,
  input  logic d1,
  output logic y
);
  assign y = (sel & d1) | (~sel & d0);
endmodule
