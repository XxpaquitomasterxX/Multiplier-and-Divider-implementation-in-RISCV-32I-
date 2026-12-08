`timescale 1ns/1ps
// =============================================================================
// remainder_reg.sv - Level 2 (Architecture Document v0.2, 4.3.2, Table 14, Fig. 5)
// 2N-bit Remainder register of Fig. 3.8: parallel load and write of the ALU
// result (R - D in RUN, step 1; R + D in RESTORE, step 2b).
//   next = rst ? '0 : load ? load_val : we ? wr_data : q;
// Components: mux2 #(W) (load_val vs wr_data, sel = load),
//             reg_en #(W) with enable = load | we.
// =============================================================================
module remainder_reg #(
  parameter int W = 64                  // 2N
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         load,            // load load_val
  input  logic         we,              // write wr_data (rem_we)
  input  logic [W-1:0] load_val,        // {N'b0, dividend}
  input  logic [W-1:0] wr_data,         // ALU result alu_y
  output logic [W-1:0] q
);
  logic [W-1:0] q_next;                 // load ? load_val : wr_data

  mux2 #(.W(W)) u_mux_load (
    .sel(load),
    .d0 (wr_data),
    .d1 (load_val),
    .y  (q_next)
  );

  reg_en #(.W(W)) u_reg (
    .clk(clk),
    .rst(rst),
    .en (load | we),
    .d  (q_next),
    .q  (q)
  );
endmodule
