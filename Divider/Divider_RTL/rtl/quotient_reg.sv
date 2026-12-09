`timescale 1ns/1ps
// =============================================================================
// quotient_reg.sv - Level 2 (Architecture Document v0.2, 4.3.3, Table 15, Fig. 6)
// N-bit Quotient register of Fig. 3.8: shift left by one inserting the new
// quotient bit at the LSB. Loads 0 (normal start) or all ones (divide by zero).
//   next = rst ? '0 : load ? (fill ? '1 : '0) : shift_en ? {q[W-2:0], bit_in} : q;
// Components: shl1 #(W), two mux2 #(W) (fill value, then load),
//             reg_en #(W) with enable = load | shift_en.
// =============================================================================
module quotient_reg #(
  parameter int W = 32                  // N
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         load,            // load the initial value
  input  logic         fill,            // initial value: 1 -> all ones, 0 -> zero
  input  logic         shift_en,        // shift left and insert bit_in (iter_en)
  input  logic         bit_in,          // new quotient bit (q_bit)
  output logic [W-1:0] q
);
  logic [W-1:0] q_shl;                  // {q[W-2:0], bit_in}
  logic [W-1:0] init_val;               // fill ? '1 : '0
  logic [W-1:0] q_next;                 // load ? init_val : q_shl

  shl1 #(.W(W)) u_shl1 (
    .d   (q),
    .s_in(bit_in),
    .y   (q_shl)
  );

  mux2 #(.W(W)) u_mux_fill (
    .sel(fill),
    .d0 ({W{1'b0}}),
    .d1 ({W{1'b1}}),
    .y  (init_val)
  );

  mux2 #(.W(W)) u_mux_load (
    .sel(load),
    .d0 (q_shl),
    .d1 (init_val),
    .y  (q_next)
  );

  // Not enabled -> hold; enabled and !load -> shift_en = 1 -> q_shl.
  reg_en #(.W(W)) u_reg (
    .clk(clk),
    .rst(rst),
    .en (load | shift_en),
    .d  (q_next),
    .q  (q)
  );
endmodule
