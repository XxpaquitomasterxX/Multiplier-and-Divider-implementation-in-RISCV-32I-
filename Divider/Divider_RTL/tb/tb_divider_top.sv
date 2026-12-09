`timescale 1ns/1ps
// =============================================================================
// tb_divider_top.sv  -  Level-1 testbench (Architecture Document v0.2, 3.3.1)
// -----------------------------------------------------------------------------
// Written ONLY from the architecture document, before and independently of the
// RTL (VR-01). Expected values come from:
//   * reference model  : q = a / b, r = a % b (language operators)        VR-01
//   * timing model     : B = 2N + 2 - popcount(q), done at B + 1           FR-04
//   * divide by zero   : q = '1, r = a, div_by_zero = 1, done after 1      FR-08
//   * Appendix B       : directed vectors T01..T15 (N = 32) + busy column
//   * Section 2.6/Fig10: cycle trace of 7 / 2 with N = 4                   FR-03
//   * Section 4.7/8.2  : invariants I1..I7 and illegal status codes (SVA)  VR-05
// The only DUT internals referenced are the nets named in the document:
//   Table 12 -> rem_q, div_q, quo_q ;  Section 5 / Fig. 8 -> state, cnt.
// Instance name of control_fsm inside divider_top is not fixed by the document;
// it is set once in the FSM_PATH macro below.
//
// Parameters: N (4, 8, 32 per 3.3.1), CLK_PERIOD, NUM_RANDOM, EXHAUSTIVE.
// Plusargs  : +VERBOSE  prints one PASS/FAIL line for every random/exhaustive
//             vector (directed and sequence tests always print).
// =============================================================================
`ifndef FSM_PATH
  `define FSM_PATH dut.u_control_fsm
`endif

module tb_divider_top;

  // ---------------------------------------------------------------- params
  parameter int N          = 32;
  parameter int CLK_PERIOD = 10;            // ns, simulation only (DD-07)
  parameter int NUM_RANDOM = 10000;         // VR-02: at least 10 000
  parameter bit EXHAUSTIVE = (N <= 8);      // full valid range for small N

  localparam int W2    = 2 * N;
  localparam int CNT_W = $clog2(N + 2);     // DD-12
  localparam int WDOG  = 2 * N + 10;        // watchdog, 3.3.1
  localparam logic [N-1:0] DIV_LIMIT = {1'b1, {(N-1){1'b0}}};   // 2^(N-1)
  localparam logic [N-1:0] ALL_ONES  = {N{1'b1}};

  // State codes from DD-11 / Table 22 (independent of the RTL enum)
  localparam logic [1:0] S_IDLE = 2'b00, S_RUN = 2'b01,
                         S_DONE = 2'b10, S_RESTORE = 2'b11;

  // ---------------------------------------------------------------- DUT I/O
  logic          clk = 1'b0;
  logic          rst, start;
  logic [N-1:0]  dividend, divisor;
  wire  [N-1:0]  quotient, remainder;
  wire           busy, done, div_by_zero;

  divider_top #(.N(N)) dut (
    .clk        (clk),
    .rst        (rst),
    .start      (start),
    .dividend   (dividend),
    .divisor    (divisor),
    .quotient   (quotient),
    .remainder  (remainder),
    .busy       (busy),
    .done       (done),
    .div_by_zero(div_by_zero)
  );

  always #(CLK_PERIOD / 2) clk = ~clk;

  // ---------------------------------------------------------------- scoreboard
  int    n_vec      = 0;   // result vectors checked
  int    n_fail     = 0;   // result vector failures
  int    n_seq      = 0;   // sequence checks (T16..T22, reset, trace)
  int    n_seq_fail = 0;
  int    n_sva_fail = 0;
  string t06_report = "not run";
  bit    verbose;

  // values measured by the last run_op (used by T22)
  int    last_lat, last_nbusy;

  // ---------------------------------------------------------------- models
  // Reference model (VR-01, 3.3.1). Uses only the document.
  function automatic void ref_model(input  logic [N-1:0] a, b,
                                    output logic [N-1:0] q, r,
                                    output logic         dz,
                                    output int           busy_cycles);
    if (b == '0) begin
      q = ALL_ONES; r = a; dz = 1'b1; busy_cycles = 0;       // FR-08
    end else begin
      q = a / b;    r = a % b; dz = 1'b0;
      busy_cycles = 2 * N + 2 - $countones(q);               // FR-04
    end
  endfunction

  function automatic logic [N-1:0] rand_n();
    logic [63:0] r;
    r = {$urandom, $urandom};
    return r[N-1:0];
  endfunction

  // Random divisor in the valid range 1 <= d < 2^(N-1), weighted toward
  // divisors close to 2^(N-1) (VR-02).
  function automatic logic [N-1:0] rand_divisor();
    logic [N-1:0] d, k, span;
    int sel;
    span = DIV_LIMIT - 1'b1;                       // largest in-range divisor
    sel  = $urandom_range(0, 99);
    if (sel < 25) begin                            // close to 2^(N-1)
      k = N'($urandom_range(0, 255));
      if (k >= span) k = k % span;
      d = span - k;
    end else if (sel < 40) begin                   // small divisors
      d = N'($urandom_range(1, 255));
      if (d > span) d = (d % span) + 1'b1;
    end else if (sel < 70) begin                   // uniform
      d = rand_n() & span;
    end else begin                                 // random magnitude
      d = (rand_n() & span) >> $urandom_range(0, N - 2);
    end
    if (d == '0) d = 1;
    return d;
  endfunction

  function automatic logic [N-1:0] rand_dividend(input logic [N-1:0] d);
    int sel;
    sel = $urandom_range(0, 99);
    case (sel)
      0, 1:    return '0;
      2, 3:    return ALL_ONES;
      4:       return d;
      5:       return d - 1'b1;
      6:       return DIV_LIMIT;
      7:       return d * N'($urandom_range(1, 7));
      default: return rand_n();
    endcase
  endfunction

  // ---------------------------------------------------------------- driver
  // run_op: drives operands, holds start for `hold` cycles (DD-10), releases it
  // and measures busy width and done latency counted from the last cycle with
  // start = 1. All tasks start and end right after a falling clock edge
  // (inputs driven on the falling edge, Section 6.3).
  //   gap      : idle cycles (start = 0) before start is asserted
  //   use_pre  : drive (a_pre, b_pre) on all held cycles except the last (T22)
  //   tbl_busy : busy column of Table 34 (-1 when not applicable)
  task automatic run_op(input logic [N-1:0] a, b,
                        input string        name,
                        input int           hold     = 1,
                        input int           gap      = 2,
                        input bit           quiet    = 1'b0,
                        input bit           use_pre  = 1'b0,
                        input logic [N-1:0] a_pre    = '0,
                        input logic [N-1:0] b_pre    = '0,
                        input int           tbl_busy = -1);
    logic [N-1:0] q_exp, r_exp, b_held;
    logic         dz_exp;
    int           b_exp, k, nbusy, lat;
    bit           contiguous, held_ok, ok;

    repeat (gap) @(negedge clk);

    // ---- start phase (FR-05, DD-10)
    held_ok = 1'b1;
    for (int h = 0; h < hold; h++) begin
      if (use_pre && (h < hold - 1)) begin dividend = a_pre; divisor = b_pre; end
      else                           begin dividend = a;     divisor = b;     end
      start = 1'b1;
      @(negedge clk);
      // T22: while start is still held, the divider is in initialisation:
      // after an edge that loaded a non-zero divisor, state is RUN (busy = 1).
      if (h < hold - 1) begin
        b_held = use_pre ? b_pre : b;
        if (b_held != '0 && !(busy && !done)) held_ok = 1'b0;
      end
    end

    // ---- release start; operands may change from now on (FR-05 / T17)
    start    = 1'b0;
    dividend = rand_n();
    divisor  = rand_n();

    // ---- measure (cycle k = k-th cycle after the last cycle with start = 1)
    k = 1; nbusy = 0; contiguous = 1'b1; lat = -1;
    while (lat < 0) begin
      if (done) lat = k;
      else begin
        if (busy) nbusy++; else contiguous = 1'b0;
        if (k > WDOG)
          $fatal(1, "[WATCHDOG] %s: done did not rise within 2N+10 = %0d cycles after start was released",
                 name, WDOG);
        @(negedge clk); k++;
        dividend = rand_n();                    // keep toggling the inputs
        divisor  = rand_n();
      end
    end
    last_lat   = lat;
    last_nbusy = nbusy;

    // ---- check
    ref_model(a, b, q_exp, r_exp, dz_exp, b_exp);

    if (b >= DIV_LIMIT) begin                   // out of valid range (DD-08)
      t06_report = $sformatf("%h / %h -> HW q=%h r=%h busy=%0d (math q=%h r=%h)",
                             a, b, quotient, remainder, nbusy, q_exp, r_exp);
      $display("INFO %-30s OUT OF RANGE (DD-08): %s", name, t06_report);
      return;
    end

    ok = (quotient === q_exp) && (remainder === r_exp) &&
         (div_by_zero === dz_exp) && contiguous &&
         (nbusy == b_exp) && (lat == b_exp + 1) && held_ok;
    if (tbl_busy >= 0 && tbl_busy != b_exp) begin
      $display("ERROR %s: Table 34 busy (%0d) disagrees with 2N+2-popcount(q) (%0d)",
               name, tbl_busy, b_exp);
      ok = 1'b0;
    end

    n_vec++;
    if (!ok) n_fail++;
    if (!ok || !quiet || verbose)
      $display("%s %-30s a=%h b=%h | q=%h r=%h dz=%b busy=%0d lat=%0d%s | exp q=%h r=%h dz=%b busy=%0d lat=%0d",
               ok ? "PASS" : "FAIL", name, a, b, quotient, remainder, div_by_zero,
               nbusy, lat, contiguous ? "" : " (busy not contiguous)",
               q_exp, r_exp, dz_exp, b_exp, b_exp + 1);
  endtask

  // Assert start for one cycle and release it, without waiting for done.
  task automatic launch(input logic [N-1:0] a, b);
    dividend = a; divisor = b; start = 1'b1;
    @(negedge clk);
    start = 1'b0; dividend = rand_n(); divisor = rand_n();
  endtask

  task automatic seq_result(input bit ok, input string name, input string info);
    n_seq++;
    if (!ok) n_seq_fail++;
    $display("%s %-30s %s", ok ? "PASS" : "FAIL", name, info);
  endtask

  function automatic bit outputs_are_reset();
    return (busy === 1'b0) && (done === 1'b0) && (div_by_zero === 1'b0) &&
           (quotient === '0) && (remainder === '0);
  endfunction

  // ---------------------------------------------------------------- tests
  // Section 2.6 / Figure 10 (N = 4 only): register state at the start of every
  // busy cycle of 7 / 2, then 5 / 0 one cycle after DONE.
  task automatic test_trace_n4();
    // {quo_q, div_q, rem_q, state} from Table 6 (rows 0 RUN .. end DONE)
    logic [N-1:0]  tq [9];
    logic [W2-1:0] td [9], tr [9];
    logic [1:0]    ts [9];
    bit ok;
    string info;
    tq = '{4'b0000, 4'b0000, 4'b0000, 4'b0000, 4'b0000, 4'b0000, 4'b0000, 4'b0001, 4'b0011};
    td = '{8'b0010_0000, 8'b0010_0000, 8'b0001_0000, 8'b0001_0000,
           8'b0000_1000, 8'b0000_1000, 8'b0000_0100, 8'b0000_0010, 8'b0000_0001};
    tr = '{8'b0000_0111, 8'b1110_0111, 8'b0000_0111, 8'b1111_0111,
           8'b0000_0111, 8'b1111_1111, 8'b0000_0111, 8'b0000_0011, 8'b0000_0001};
    ts = '{S_RUN, S_RESTORE, S_RUN, S_RESTORE, S_RUN, S_RESTORE, S_RUN, S_RUN, S_DONE};

    ok = 1'b1; info = "";
    @(negedge clk);                          // Fig. 10 cycle 0: IDLE, start = 0
    launch(4'd7, 4'd2);                      // cycle 1: start = 1 ; now in cycle 2
    dividend = '0; divisor = '0;             // Fig. 10 drives 0 after start
    for (int i = 0; i < 9; i++) begin
      if (dut.quo_q !== tq[i] || dut.div_q !== td[i] || dut.rem_q !== tr[i] ||
          `FSM_PATH.state !== ts[i]) begin
        ok = 1'b0;
        info = {info, $sformatf(" row%0d: Q=%b D=%b R=%b st=%b (exp %b %b %b %b);",
                i, dut.quo_q, dut.div_q, dut.rem_q, `FSM_PATH.state, tq[i], td[i], tr[i], ts[i])};
      end
      if ((i < 8) && !(busy && !done)) begin ok = 1'b0; info = {info, $sformatf(" busy low in row %0d;", i)}; end
      if (i < 8) begin @(negedge clk); dividend = '0; divisor = '0; end
    end
    // now in Fig. 10 cycle 10 (first DONE cycle)
    if (!(done && !busy && quotient == 4'd3 && remainder == 4'd1 && `FSM_PATH.cnt == N + 1))
      begin ok = 1'b0; info = {info, " DONE values/cnt wrong;"}; end
    seq_result(ok, "Sec2.6/Fig10 trace 7/2 (N=4)", ok ? "8 busy cycles, 3 RESTORE, Q=3 R=1, cnt=5" : info);

    // Fig. 10 cycles 11..13: start with 5 / 0 one cycle after DONE
    @(negedge clk);                          // cycle 11
    dividend = 4'd5; divisor = 4'd0; start = 1'b1;
    @(negedge clk);                          // cycle 12
    start = 1'b0; dividend = '0; divisor = '0;
    ok = done && !busy && div_by_zero && quotient == 4'd15 && remainder == 4'd5 && `FSM_PATH.cnt == 0;
    seq_result(ok, "Fig10 5/0 after DONE (N=4)",
               $sformatf("done=%b dz=%b Q=%0d R=%0d cnt=%0d", done, div_by_zero, quotient, remainder, `FSM_PATH.cnt));
  endtask

  // Appendix B, Table 34 (N = 32)
  task automatic directed_n32();
    run_op(32'h00000000, 32'h00000001, "T01 zero dividend",           .tbl_busy(66));
    run_op(32'h00000007, 32'h00000002, "T02 book example",            .tbl_busy(64));
    run_op(32'h00000064, 32'h00000007, "T03 small values",            .tbl_busy(63));
    run_op(32'h00000003, 32'h0000000A, "T04 dividend < divisor",      .tbl_busy(66));
    run_op(32'hFFFFFFFF, 32'h00000001, "T05 max / 1 (shortest)",      .tbl_busy(34));
    run_op(32'hFFFFFFFF, 32'hFFFFFFFF, "T06 out of range max/max");
    run_op(32'h00000005, 32'h7FFFFFFF, "T07 largest in-range div",    .tbl_busy(66));
    run_op(32'h12345678, 32'h40000000, "T08 large divisor",           .tbl_busy(66));
    run_op(32'hFFFFFFFF, 32'h7FFFFFFF, "T09 max / largest in-range",  .tbl_busy(65));
    run_op(32'hFFFFFFFF, 32'h40000001, "T10 divisor = 2^30 + 1",      .tbl_busy(64));
    run_op(32'h80000000, 32'h00000003, "T11 dividend = 2^31",         .tbl_busy(51));
    run_op(32'hDEADBEEF, 32'h00001234, "T12 mixed",                   .tbl_busy(55));
    run_op(32'h0000ABCD, 32'h0000ABCD, "T13 equal operands",          .tbl_busy(65));
    run_op(32'h00003039, 32'h00000000, "T15 divide by zero");
  endtask

  // Same cases scaled to any N (used for N != 32)
  task automatic directed_generic();
    logic [N-1:0] dmax;
    dmax = DIV_LIMIT - 1'b1;
    run_op('0,        N'(1), "T01 zero dividend");
    run_op(N'(7),     N'(2), "T02 book example");
    run_op(N'(3),     N'(5), "T04 dividend < divisor");
    run_op(ALL_ONES,  N'(1), "T05 max / 1 (shortest)");
    run_op(ALL_ONES,  ALL_ONES, "T06 out of range max/max");
    run_op(N'(5),     dmax,  "T07 largest in-range div");
    run_op(ALL_ONES,  dmax,  "T09 max / largest in-range");
    run_op(DIV_LIMIT, N'(3), "T11 dividend = 2^(N-1)");
    run_op(dmax,      dmax,  "T13 equal operands");
    run_op(N'(5),     '0,    "T15 divide by zero");
  endtask

  // T17 operand capture: operands change right after the start cycle
  // (run_op already scrambles them on every vector; this one is explicit).
  task automatic test_t17();
    run_op(N'(100) & ALL_ONES, N'(7), "T17 operand capture", .gap(1));
  endtask

  // T18 hold: in DONE with start = 0, outputs unchanged while inputs toggle
  task automatic test_t18();
    logic [N-1:0] q0, r0; logic dz0; bit ok;
    run_op(ALL_ONES, N'(3), "T18 setup");
    q0 = quotient; r0 = remainder; dz0 = div_by_zero; ok = 1'b1;
    for (int i = 0; i < 8; i++) begin
      dividend = rand_n(); divisor = rand_n();
      @(negedge clk);
      if (!(done && !busy && quotient === q0 && remainder === r0 && div_by_zero === dz0)) ok = 1'b0;
    end
    seq_result(ok, "T18 hold results in DONE", "8 cycles, inputs toggling");
    // same for a divide-by-zero result
    run_op(N'(9), '0, "T18 setup div0");
    q0 = quotient; r0 = remainder; dz0 = div_by_zero; ok = 1'b1;
    for (int i = 0; i < 8; i++) begin
      dividend = rand_n(); divisor = rand_n();
      @(negedge clk);
      if (!(done && quotient === q0 && remainder === r0 && div_by_zero === 1'b1)) ok = 1'b0;
    end
    seq_result(ok, "T18 hold div0 result in DONE", "8 cycles, inputs toggling");
  endtask

  // T19 restart: new start ~10 cycles into an operation (FR-07)
  task automatic test_t19();
    bit ok;
    @(negedge clk);
    launch('0, N'(1));                       // first op: longest case, B = 2N + 2 (FR-04)
    ok = 1'b1;
    repeat (9) begin
      if (!(busy && !done)) ok = 1'b0;
      @(negedge clk);
    end
    seq_result(ok, "T19 first op still busy", "no done before restart");
    run_op(N'(7), N'(2), "T19 restart (second op)", .gap(0));
    // and a restart into divide by zero while busy
    @(negedge clk);
    launch(ALL_ONES, N'(3));
    repeat (5) @(negedge clk);
    run_op(N'(77), '0, "T19 restart into div0", .gap(0));
  endtask

  // T20 reset mid-operation (FR-09): during RUN and during RESTORE
  task automatic test_t20();
    bit ok;
    for (int which = 0; which < 2; which++) begin
      @(negedge clk);
      launch(N'(7), N'(2));                  // iteration 0: RUN then RESTORE
      repeat (2 + which) @(negedge clk);     // which=0 -> RUN, which=1 -> RESTORE
      rst = 1'b1;
      @(negedge clk);
      rst = 1'b0;
      ok = outputs_are_reset();
      repeat (3) begin                       // stays in IDLE without start
        @(negedge clk);
        if (!outputs_are_reset()) ok = 1'b0;
      end
      seq_result(ok, which ? "T20 reset during RESTORE" : "T20 reset during RUN",
                 $sformatf("busy=%b done=%b dz=%b q=%h r=%h", busy, done, div_by_zero, quotient, remainder));
      run_op(N'(11), N'(3), "T20 recovery after reset", .gap(0));
    end
    // reset has priority over start (FR-09)
    @(negedge clk);
    rst = 1'b1; start = 1'b1; dividend = N'(9); divisor = N'(2);
    @(negedge clk);
    rst = 1'b0; start = 1'b0;
    ok = outputs_are_reset();
    @(negedge clk);
    if (!outputs_are_reset()) ok = 1'b0;
    seq_result(ok, "T20 rst has priority over start", "start ignored while rst = 1");
  endtask

  // T21 back-to-back: second start in the first DONE cycle
  task automatic test_t21();
    run_op(N'(100) & ALL_ONES, N'(3), "T21 back-to-back #1");
    run_op(ALL_ONES,           N'(5), "T21 back-to-back #2", .gap(0));
    run_op(N'(6),              '0,    "T21 back-to-back #3 div0", .gap(0));
    run_op(N'(13),             N'(4), "T21 back-to-back #4", .gap(0));
  endtask

  // T22 held start (DD-10): hold N cycles, change operands on the last one
  task automatic test_t22();
    int lat_held, busy_held, lat_one, busy_one;
    logic [N-1:0] a_last, b_last;
    bit ok;
    a_last = ALL_ONES >> 1;
    b_last = N'(3);
    run_op(a_last, b_last, "T22 held start (N cycles)", .hold(N),
           .use_pre(1'b1), .a_pre(N'(5)), .b_pre(N'(1)));
    lat_held = last_lat; busy_held = last_nbusy;
    run_op(a_last, b_last, "T22 reference 1-cycle start");
    lat_one = last_lat; busy_one = last_nbusy;
    ok = (lat_held == lat_one) && (busy_held == busy_one);
    seq_result(ok, "T22 held == 1-cycle timing",
               $sformatf("held: busy=%0d lat=%0d  one: busy=%0d lat=%0d", busy_held, lat_held, busy_one, lat_one));
    // held start with divide by zero stays in DONE with div_by_zero = 1
    run_op(N'(3), '0, "T22 held start div0", .hold(4));
  endtask

  task automatic random_vectors();
    logic [N-1:0] a, b;
    int hold, gap;
    $display("---- T14 random: %0d vectors, 1 <= divisor < 2^(N-1)", NUM_RANDOM);
    for (int i = 0; i < NUM_RANDOM; i++) begin
      b    = rand_divisor();
      a    = rand_dividend(b);
      hold = ($urandom_range(0, 9) == 0) ? $urandom_range(2, 4) : 1;
      gap  = $urandom_range(0, 2);
      run_op(a, b, $sformatf("T14 random #%0d", i), .hold(hold), .gap(gap), .quiet(1'b1));
      if ((i + 1) % 2000 == 0) $display("     ... %0d random vectors, %0d failures", i + 1, n_fail);
    end
  endtask

  task automatic exhaustive_vectors();
    longint unsigned na;
    na = longint'(1) << N;
    $display("---- T14 exhaustive (N=%0d): every dividend x every divisor in [0, 2^(N-1))", N);
    for (longint unsigned ia = 0; ia < na; ia++) begin
      for (longint unsigned ib = 0; ib < longint'(DIV_LIMIT); ib++) begin
        run_op(N'(ia), N'(ib), "T14 exhaustive", .gap(0), .quiet(1'b1));
      end
    end
    $display("     ... exhaustive done: %0d vectors so far, %0d failures", n_vec, n_fail);
  endtask

  // ---------------------------------------------------------------- main
  initial begin
    verbose = $test$plusargs("VERBOSE");
    $display("==================================================================");
    $display(" tb_divider_top  N=%0d  CLK_PERIOD=%0d ns  valid divisor < 0x%h", N, CLK_PERIOD, DIV_LIMIT);
    $display("==================================================================");

    // Reset: held high for two rising edges at time 0 (3.3.1)
    rst = 1'b1; start = 1'b0; dividend = '0; divisor = '0;
    repeat (2) @(posedge clk);
    @(negedge clk);
    rst = 1'b0;
    seq_result(outputs_are_reset(), "Reset values (6.2)", "busy=0 done=0 dz=0 q=0 r=0");

    if (N == 4) test_trace_n4();

    $display("---- Directed vectors (Appendix B) + T16 latency");
    if (N == 32) directed_n32();
    else         directed_generic();

    $display("---- Sequence checks T17..T22");
    test_t17();
    test_t18();
    test_t19();
    test_t20();
    test_t21();
    test_t22();

    if (EXHAUSTIVE) exhaustive_vectors();
    random_vectors();

    repeat (3) @(negedge clk);
    $display("==================================================================");
    $display(" SUMMARY N=%0d", N);
    $display("   result vectors : %0d checked, %0d failed", n_vec, n_fail);
    $display("   sequence checks: %0d checked, %0d failed", n_seq, n_seq_fail);
    $display("   SVA failures   : %0d", n_sva_fail);
    $display("   T06 (DD-08)    : %s", t06_report);
    $display(" RESULT: %s", (n_fail == 0 && n_seq_fail == 0 && n_sva_fail == 0) ? "PASS" : "FAIL");
    $display("==================================================================");
    $finish;
  end

  // ================================================================= SVA (VR-05)
  // Operands captured on the last edge with start = 1 (FR-05), tracked by the
  // testbench itself so the invariants do not trust any RTL register.
  logic [N-1:0] dvd_loaded, div_loaded;
  always @(posedge clk) begin
    if (rst)        begin dvd_loaded <= '0;       div_loaded <= '0;      end
    else if (start) begin dvd_loaded <= dividend; div_loaded <= divisor; end
  end
  wire range_ok  = (div_loaded < DIV_LIMIT);      // valid range or zero
  wire normal_op = (div_loaded != '0);

  // consecutive busy cycles since the last start (I7)
  int unsigned busy_run;
  always @(posedge clk) begin
    if (rst || start) busy_run <= 0;
    else if (busy)    busy_run <= busy_run + 1;
  end

  wire [1:0]       st    = `FSM_PATH.state;
  wire [CNT_W-1:0] cnt   = `FSM_PATH.cnt;
  wire [W2-1:0]    rem_q = dut.rem_q;
  wire [W2-1:0]    div_q = dut.div_q;

  function automatic logic [W2-1:0] div_aligned(input logic [N-1:0] d, input int sh);
    logic [W2-1:0] v;
    v = {d, {N{1'b0}}};
    return v >> sh;
  endfunction

  function automatic bit i4_ok(input logic [N-1:0] q, r, a, d);
    logic [W2-1:0] lhs;
    lhs = W2'(q) * W2'(d) + W2'(r);
    return (lhs == W2'(a)) && (r < d);
  endfunction

`ifndef NO_SVA
  // Failure reporting for every assertion: count and print.
  function automatic void sva_fail(input string msg);
    n_sva_fail++;
    $error("%s", msg);
  endfunction

  // ---- illegal status codes (Section 8.2)
  a_st_busy_done: assert property (@(posedge clk) disable iff (rst) !(busy && done))
    else sva_fail($sformatf("SVA 8.2: busy and done together"));
  a_st_dz_done:   assert property (@(posedge clk) disable iff (rst) div_by_zero |-> done)
    else sva_fail($sformatf("SVA 8.2: div_by_zero = 1 while not done"));

  // ---- invariants (Section 4.7)
  a_I1: assert property (@(posedge clk) disable iff (rst)
          (range_ok && st != S_RESTORE) |-> (rem_q[W2-1:N] == '0))
    else sva_fail($sformatf("SVA I1: rem_q upper half = %h (state %b)", rem_q[W2-1:N], st));

  a_I2: assert property (@(posedge clk) disable iff (rst)
          (normal_op && st != S_IDLE) |-> (div_q == div_aligned(div_loaded, int'(cnt))))
    else sva_fail($sformatf("SVA I2: div_q=%h expected %h (cnt=%0d)", div_q, div_aligned(div_loaded, int'(cnt)), cnt));

  a_I3: assert property (@(posedge clk) disable iff (rst)
          (range_ok && normal_op && ((st == S_RUN && cnt >= 1) || st == S_DONE))
          |-> (rem_q < div_aligned(div_loaded, int'(cnt) - 1)))
    else sva_fail($sformatf("SVA I3: rem_q=%h not < %h (cnt=%0d)", rem_q, div_aligned(div_loaded, int'(cnt) - 1), cnt));

  a_I4: assert property (@(posedge clk) disable iff (rst)
          (st == S_DONE && done && !div_by_zero && range_ok)
          |-> i4_ok(quotient, remainder, dvd_loaded, div_loaded))
    else sva_fail($sformatf("SVA I4: %h*%h+%h != %h or r >= d", quotient, div_loaded, remainder, dvd_loaded));

  a_I5: assert property (@(posedge clk) disable iff (rst) (cnt <= N + 1))
    else sva_fail($sformatf("SVA I5: cnt = %0d > N+1", cnt));

  a_I6: assert property (@(posedge clk) disable iff (rst)
          (st == S_RESTORE && range_ok) |-> rem_q[W2-1])
    else sva_fail($sformatf("SVA I6: RESTORE with non-negative rem_q=%h", rem_q));

  a_I7: assert property (@(posedge clk) disable iff (rst)
          ($rose(done) && !div_by_zero && range_ok && !$past(start))
          |-> (busy_run == 2 * N + 2 - $countones(quotient)))
    else sva_fail($sformatf("SVA I7: busy lasted %0d, expected %0d", busy_run, 2 * N + 2 - $countones(quotient)));

  // ---- interface protocol (Sections 5.4, 7.3, 7.4, FR-06, FR-08, FR-09)
  a_start_nz: assert property (@(posedge clk) disable iff (rst)
          (start && divisor != '0) |=> (busy && !done && !div_by_zero))
    else sva_fail($sformatf("SVA 7.4: busy must rise 1 cycle after start"));

  a_start_z:  assert property (@(posedge clk) disable iff (rst)
          (start && divisor == '0) |=> (done && !busy && div_by_zero &&
                                        quotient == ALL_ONES && remainder == $past(dividend)))
    else sva_fail($sformatf("SVA FR-08: divide-by-zero response wrong"));

  a_hold:     assert property (@(posedge clk) disable iff (rst)
          (done && !start) |=> (done && $stable(quotient) && $stable(remainder) && $stable(div_by_zero)))
    else sva_fail($sformatf("SVA FR-06: results not held in DONE"));

  a_idle:     assert property (@(posedge clk) disable iff (rst)
          (!busy && !done && !start) |=> (!busy && !done))
    else sva_fail($sformatf("SVA: left IDLE without start"));

  a_reset:    assert property (@(posedge clk)
          rst |=> (!busy && !done && !div_by_zero && quotient == '0 && remainder == '0 && cnt == '0))
    else sva_fail($sformatf("SVA FR-09: reset values wrong"));

  a_no_x:     assert property (@(posedge clk) disable iff (rst)
          start |-> !$isunknown({dividend, divisor}))
    else sva_fail($sformatf("SVA 8.3: X/Z on operands while start = 1"));
`endif

  // ---------------------------------------------------------------- waves
`ifdef DUMP_VCD
  initial begin
    $dumpfile("tb_divider_top.vcd");
    $dumpvars(0, tb_divider_top);
  end
`endif

endmodule
