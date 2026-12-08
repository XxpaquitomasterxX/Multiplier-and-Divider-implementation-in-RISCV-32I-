`timescale 1ns/1ps
// =============================================================================
// divider_top.sv - Level 1 (Architecture Document v0.2, 4.2, Section 7, Fig. 3)
// 32-bit (parameter N) unsigned sequential restoring divider, Patterson &
// Hennessy RISC-V 2nd ed., Figs. 3.8 / 3.9.
// No logic of its own apart from constant concatenations and wiring: it only
// instantiates and connects the five level-2 blocks.
//
// Interface (7.1, 7.3): start is level-sensitive (DD-10); results are valid
// while done = 1; valid divisor range 1 .. 2^(N-1) - 1 (DD-08); divisor = 0
// gives quotient = '1, remainder = dividend, div_by_zero = 1 (FR-08).
// =============================================================================
module divider_top #(
  parameter int N = 32                  // operand width (>= 2)
) (
  input  logic         clk,
  input  logic         rst,             // synchronous, active-high
  input  logic         start,           // level-sensitive load command
  input  logic [N-1:0] dividend,
  input  logic [N-1:0] divisor,
  output logic [N-1:0] quotient,
  output logic [N-1:0] remainder,
  output logic         busy,
  output logic         done,
  output logic         div_by_zero
);
  localparam int W2 = 2 * N;

  // ---------------------------------------------------------------- internal nets (Table 12)
  logic [W2-1:0] div_q;                 // Divisor register contents
  logic [W2-1:0] rem_q;                 // Remainder register contents
  logic [N-1:0]  quo_q;                 // Quotient register contents
  logic [W2-1:0] alu_y;                 // rem_q - div_q (RUN) / rem_q + div_q (RESTORE)
  logic          neg;                   // alu_y[2N-1]
  logic          q_bit;
  logic          load;
  logic          q_fill;
  logic          iter_en;
  logic          rem_we;
  logic          alu_sub;

  // ---------------------------------------------------------------- constant formatting
  logic [W2-1:0] div_load_val;
  logic [W2-1:0] rem_load_val;

  assign div_load_val = {divisor, {N{1'b0}}};     // divisor in the upper half
  assign rem_load_val = {{N{1'b0}}, dividend};    // dividend zero-extended
  assign neg          = alu_y[W2-1];              // sign bit (DD-08)
  assign remainder    = rem_q[N-1:0];             // upper half 0 when valid (I1)
  assign quotient     = quo_q;

  // ---------------------------------------------------------------- level-2 instances
  divisor_reg #(.W(W2)) u_divisor_reg (
    .clk     (clk),
    .rst     (rst),
    .load    (load),
    .shift_en(iter_en),
    .load_val(div_load_val),
    .q       (div_q)
  );

  remainder_reg #(.W(W2)) u_remainder_reg (
    .clk     (clk),
    .rst     (rst),
    .load    (load),
    .we      (rem_we),
    .load_val(rem_load_val),
    .wr_data (alu_y),
    .q       (rem_q)
  );

  quotient_reg #(.W(N)) u_quotient_reg (
    .clk     (clk),
    .rst     (rst),
    .load    (load),
    .fill    (q_fill),
    .shift_en(iter_en),
    .bit_in  (q_bit),
    .q       (quo_q)
  );

  alu #(.W(W2)) u_alu (
    .a   (rem_q),
    .b   (div_q),
    .sub (alu_sub),
    .y   (alu_y),
    .cout()                             // unused in this version (DD-08)
  );

  control_fsm #(.N(N)) u_control_fsm (
    .clk        (clk),
    .rst        (rst),
    .start      (start),
    .divisor    (divisor),
    .neg        (neg),
    .load       (load),
    .q_fill     (q_fill),
    .iter_en    (iter_en),
    .rem_we     (rem_we),
    .alu_sub    (alu_sub),
    .q_bit      (q_bit),
    .busy       (busy),
    .done       (done),
    .div_by_zero(div_by_zero)
  );
endmodule
