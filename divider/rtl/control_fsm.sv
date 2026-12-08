`timescale 1ns/1ps
// =============================================================================
// control_fsm.sv - Level 2 (Architecture Document v0.2, 4.3.5, Section 5, Fig. 8)
// "Control / test" block of Fig. 3.8: state machine, iteration counter,
// zero detector and div_by_zero flag.
//
// States (DD-11, Table 22):  IDLE 2'b00, RUN 2'b01, DONE 2'b10, RESTORE 2'b11
// Transitions (Table 23, first match wins; rst is handled inside every register):
//   any      start &  divisor_zero  -> DONE     (load, q_fill)
//   any      start & !divisor_zero  -> RUN      (load)
//   IDLE     otherwise              -> IDLE
//   RUN      !neg & !last           -> RUN      (rem_we, iter_en, q_bit = 1)
//   RUN      !neg &  last           -> DONE     (same, final iteration)
//   RUN       neg                   -> RESTORE  (rem_we)
//   RESTORE  !last                  -> RUN      (alu_sub = 0, rem_we, iter_en, q_bit = 0)
//   RESTORE   last                  -> DONE     (same, final iteration)
//   DONE     otherwise              -> DONE
//   default                         -> IDLE     (AR-08 safeguard, unreachable)
// Control equations (Table 24): see the assign statements below.
// Components: reg_en #(2) (state, en = 1), counter #(CNT_W), eq_cmp #(CNT_W),
//             zero_detect #(N), dff_en (div_by_zero flag), always_comb logic.
// =============================================================================
module control_fsm #(
  parameter int N = 32
) (
  input  logic         clk,
  input  logic         rst,
  input  logic         start,
  input  logic [N-1:0] divisor,         // only for the zero detector
  input  logic         neg,             // sign bit of the ALU result
  // datapath controls (combinational, Section 5.5)
  output logic         load,
  output logic         q_fill,
  output logic         iter_en,
  output logic         rem_we,
  output logic         alu_sub,
  output logic         q_bit,
  // status (Moore outputs, decoded from registers)
  output logic         busy,
  output logic         done,
  output logic         div_by_zero
);
  localparam int CNT_W = $clog2(N + 2);               // DD-12

  typedef enum logic [1:0] {
    IDLE    = 2'b00,
    RUN     = 2'b01,
    DONE    = 2'b10,
    RESTORE = 2'b11
  } state_t;

  state_t           state, next_state;
  logic [1:0]       state_q;
  logic [CNT_W-1:0] cnt;
  logic             is_zero;                          // divisor_zero
  logic             last;                             // cnt == N

  // ---------------------------------------------------------------- zero detect
  zero_detect #(.W(N)) u_zero_detect (
    .d(divisor),
    .z(is_zero)
  );

  // ---------------------------------------------------------------- counter
  // Cleared by load, incremented by iter_en once per iteration (5.6).
  counter #(.W(CNT_W)) u_counter (
    .clk(clk),
    .rst(rst),
    .clr(load),
    .en (iter_en),
    .q  (cnt)
  );

  eq_cmp #(.W(CNT_W)) u_eq_last (
    .a (cnt),
    .b (CNT_W'(N)),
    .eq(last)
  );

  // ---------------------------------------------------------------- state register
  reg_en #(.W(2)) u_state_reg (
    .clk(clk),
    .rst(rst),
    .en (1'b1),
    .d  (next_state),
    .q  (state_q)
  );

  assign state = state_t'(state_q);

  // ---------------------------------------------------------------- div_by_zero flag
  dff_en u_dz_flag (
    .clk(clk),
    .rst(rst),
    .en (load),
    .d  (is_zero),
    .q  (div_by_zero)
  );

  // ---------------------------------------------------------------- next-state logic
  always_comb begin
    if (start) begin
      next_state = is_zero ? DONE : RUN;              // load rows (any state)
    end else begin
      case (state)
        IDLE:    next_state = IDLE;
        RUN:     if (neg)       next_state = RESTORE;
                 else if (last) next_state = DONE;
                 else           next_state = RUN;
        RESTORE: next_state = last ? DONE : RUN;
        DONE:    next_state = DONE;
        default: next_state = IDLE;                   // AR-08
      endcase
    end
  end

  // ---------------------------------------------------------------- outputs (Table 24)
  assign load    = start;
  assign q_fill  = start & is_zero;
  assign iter_en = ~start & (((state == RUN) & ~neg) | (state == RESTORE));
  assign rem_we  = ~start & ((state == RUN) | (state == RESTORE));
  assign alu_sub = (state != RESTORE);
  assign q_bit   = (state == RUN);
  assign busy    = (state == RUN) | (state == RESTORE);
  assign done    = (state == DONE);
endmodule
