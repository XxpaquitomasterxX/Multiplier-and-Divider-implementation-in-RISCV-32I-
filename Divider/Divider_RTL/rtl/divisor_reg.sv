`timescale 1ns/1ps
// =============================================================================
// divisor_reg.sv - Level 2 (Architecture Document v0.2, 4.3.1, Table 13, Fig. 4)
// 2N-bit Divisor register of Fig. 3.8: parallel load, logical shift right by 1.
//   next = rst ? '0 : load ? load_val : shift_en ? {1'b0, q[W-1:1]} : q;
// Components: shr1 #(W), two mux2 #(W) (shift/hold, then load),
//             reg_en #(W) with enable = load | shift_en.
// =============================================================================
module divisor_reg #(
  parameter int W = 64                  // 2N
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         load,            // load load_val (priority after rst)
  input  logic         shift_en,        // shift right one bit (iter_en)
  input  logic [W-1:0] load_val,        // {divisor, N'b0}
  output logic [W-1:0] q
);
  logic [W-1:0] q_shr;                  // {1'b0, q[W-1:1]}
  logic [W-1:0] q_shift_hold;           // shift_en ? q_shr : q
  logic [W-1:0] q_next;                 // load ? load_val : q_shift_hold

  shr1 #(.W(W)) u_shr1 (
    .d(q),
    .y(q_shr)
  );

  mux2 #(.W(W)) u_mux_shift (
    .sel(shift_en),
    .d0 (q),
    .d1 (q_shr),
    .y  (q_shift_hold)
  );

  mux2 #(.W(W)) u_mux_load (
    .sel(load),
    .d0 (q_shift_hold),
    .d1 (load_val),
    .y  (q_next)
  );

  reg_en #(.W(W)) u_reg (
    .clk(clk),
    .rst(rst),
    .en (load | shift_en),
    .d  (q_next),
    .q  (q)
  );
endmodule
