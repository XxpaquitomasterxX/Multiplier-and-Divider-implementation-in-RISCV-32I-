`timescale 1ns/1ps
// =============================================================================
// dff_en.sv - Level 4 leaf cell (Architecture Document v0.2, 4.5, Table 19)
// Rising-edge D flip-flop with synchronous active-high reset and enable.
// rst has priority over en (6.2, FR-09).
// =============================================================================
module dff_en (
  input  logic clk,
  input  logic rst,
  input  logic en,
  input  logic d,
  output logic q
);
  always_ff @(posedge clk) begin
    if (rst)     q <= 1'b0;
    else if (en) q <= d;
  end
endmodule
