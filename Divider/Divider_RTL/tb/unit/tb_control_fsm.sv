`timescale 1ns/1ps
// =============================================================================
// tb_control_fsm.sv - Level-2 unit test (Architecture Document v0.2, Section 5)
// The reference model below is a direct transcription of Table 23 (state
// transition table, first match wins), Table 24 (control signal equations),
// Section 5.6 (iteration counter) and DD-11 (state codes). It does not look at
// the RTL. Inputs start, divisor and neg are driven randomly (neg is a free
// input here: at this level the ALU is not connected).
// Checked every cycle: load, q_fill, iter_en, rem_we, alu_sub, q_bit, busy,
// done, div_by_zero, and the documented internal cnt (Fig. 8) and state code.
// =============================================================================
`ifndef FSM_UNIT_PATH
  `define FSM_UNIT_PATH dut
`endif

module tb_control_fsm;
  parameter int N      = 4;
  parameter int CYCLES = 40000;
  localparam int CNT_W = $clog2(N + 2);
  localparam logic [1:0] S_IDLE = 2'b00, S_RUN = 2'b01, S_DONE = 2'b10, S_RESTORE = 2'b11;

  int errors = 0, checks = 0;
  int cov [string];

  logic         clk = 1'b0, rst, start, neg;
  logic [N-1:0] divisor;
  wire          load, q_fill, iter_en, rem_we, alu_sub, q_bit, busy, done, div_by_zero;
  always #5 clk = ~clk;

  control_fsm #(.N(N)) dut (
    .clk(clk), .rst(rst), .start(start), .divisor(divisor), .neg(neg),
    .load(load), .q_fill(q_fill), .iter_en(iter_en), .rem_we(rem_we),
    .alu_sub(alu_sub), .q_bit(q_bit), .busy(busy), .done(done), .div_by_zero(div_by_zero));

  // ---------------------------------------------------------- reference model
  logic [1:0] m_state;
  int         m_cnt;
  logic       m_dz;

  wire divisor_zero = (divisor == '0);
  wire last         = (m_cnt == N);

  // Table 24 (combinational, depends on state, start, divisor_zero, neg)
  wire e_load    = start;
  wire e_q_fill  = start & divisor_zero;
  wire e_iter_en = !start & ((m_state == S_RUN & !neg) | (m_state == S_RESTORE));
  wire e_rem_we  = !start & ((m_state == S_RUN) | (m_state == S_RESTORE));
  wire e_alu_sub = (m_state != S_RESTORE);
  wire e_q_bit   = (m_state == S_RUN);
  wire e_busy    = (m_state == S_RUN) | (m_state == S_RESTORE);
  wire e_done    = (m_state == S_DONE);

  // Table 23 (sequential, first matching row wins)
  always @(posedge clk) begin
    string tr;
    if (rst) begin
      m_state <= S_IDLE; m_cnt <= 0; m_dz <= 1'b0; tr = "any->IDLE (rst)";
    end else if (start && divisor_zero) begin
      m_state <= S_DONE; m_cnt <= 0; m_dz <= 1'b1;
      tr = $sformatf("%0d->DONE (start,div0)", m_state);
    end else if (start) begin
      m_state <= S_RUN;  m_cnt <= 0; m_dz <= 1'b0;
      tr = $sformatf("%0d->RUN (start)", m_state);
    end else begin
      case (m_state)
        S_IDLE:    tr = "IDLE->IDLE";
        S_RUN:     if (!neg && !last) begin m_cnt <= m_cnt + 1; tr = "RUN->RUN"; end
                   else if (!neg)     begin m_cnt <= m_cnt + 1; m_state <= S_DONE; tr = "RUN->DONE"; end
                   else               begin m_state <= S_RESTORE; tr = "RUN->RESTORE"; end
        S_RESTORE: if (!last) begin m_cnt <= m_cnt + 1; m_state <= S_RUN;  tr = "RESTORE->RUN"; end
                   else       begin m_cnt <= m_cnt + 1; m_state <= S_DONE; tr = "RESTORE->DONE"; end
        S_DONE:    tr = "DONE->DONE";
        default:   begin m_state <= S_IDLE; tr = "default->IDLE"; end
      endcase
    end
    cov[tr] = cov.exists(tr) ? cov[tr] + 1 : 1;
  end

  task automatic chk(input bit ok, input string what);
    checks++;
    if (!ok) begin errors++; if (errors < 40) $display("FAIL t=%0t %s", $time, what); end
  endtask

  task automatic compare(input int c);
    chk({load, q_fill, iter_en, rem_we, alu_sub, q_bit} ===
        {e_load, e_q_fill, e_iter_en, e_rem_we, e_alu_sub, e_q_bit},
        $sformatf("cycle %0d st=%b start=%b dz_in=%b neg=%b: ctrl {load,fill,iter,we,sub,qbit}=%b%b%b%b%b%b exp %b%b%b%b%b%b",
                  c, m_state, start, divisor_zero, neg, load, q_fill, iter_en, rem_we, alu_sub, q_bit,
                  e_load, e_q_fill, e_iter_en, e_rem_we, e_alu_sub, e_q_bit));
    chk({busy, done, div_by_zero} === {e_busy, e_done, m_dz},
        $sformatf("cycle %0d status busy/done/dz=%b%b%b exp %b%b%b", c, busy, done, div_by_zero, e_busy, e_done, m_dz));
    chk(`FSM_UNIT_PATH.state === m_state, $sformatf("cycle %0d state=%b exp %b", c, `FSM_UNIT_PATH.state, m_state));
    chk(`FSM_UNIT_PATH.cnt   == CNT_W'(m_cnt), $sformatf("cycle %0d cnt=%0d exp %0d", c, `FSM_UNIT_PATH.cnt, m_cnt));
    chk(m_cnt <= N + 1, "I5 cnt <= N+1");
  endtask

  initial begin
    rst = 1'b1; start = 1'b0; neg = 1'b0; divisor = '0;
    @(negedge clk); @(negedge clk);
    for (int c = 0; c < CYCLES; c++) begin
      rst     = ($urandom_range(0, 499) == 0);
      // start rarely, so operations can reach DONE; sometimes held several cycles
      start   = (busy || done) ? ($urandom_range(0, 4 * N) == 0) : ($urandom_range(0, 3) == 0);
      divisor = ($urandom_range(0, 4) == 0) ? '0 : N'($urandom_range(1, (1 << (N > 16 ? 16 : N)) - 1));
      neg     = $urandom_range(0, 1);
      #1 compare(c);                     // combinational outputs settle
      @(negedge clk);
    end
    $display("tb_control_fsm (N=%0d): transition coverage:", N);
    foreach (cov[k]) $display("    %-24s %0d", k, cov[k]);
    $display("tb_control_fsm (N=%0d): %0d checks, %0d errors -> %s", N, checks, errors, errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
