`timescale 1ns/1ps
// =============================================================================
// tb_divisor_reg.sv - Level-2 unit test (Architecture Document v0.2, 4.3.1)
// Reference written from the document equation (Table 13):
//   next = rst ? '0 : load ? load_val : shift_en ? {1'b0, q[W-1:1]} : q;
// Also replays the divisor column of the Section 2.6 trace (W = 8, N = 4).
// =============================================================================
module tb_divisor_reg;
  parameter int W = 64;                 // 2N for N = 32
  int errors = 0, checks = 0;

  logic         clk = 1'b0, rst, load, shift_en;
  logic [W-1:0] load_val, exp_q;
  wire  [W-1:0] q;
  always #5 clk = ~clk;

  divisor_reg #(.W(W)) dut (.clk(clk), .rst(rst), .load(load), .shift_en(shift_en),
                            .load_val(load_val), .q(q));

  always @(posedge clk)
    exp_q <= rst ? '0 : load ? load_val : shift_en ? {1'b0, exp_q[W-1:1]} : exp_q;

  // 8-bit instance for the Section 2.6 trace (N = 4: divisor 2 -> {0010, 0000})
  logic       t_rst, t_load, t_shift;
  wire  [7:0] t_q;
  divisor_reg #(.W(8)) dut8 (.clk(clk), .rst(t_rst), .load(t_load), .shift_en(t_shift),
                             .load_val({4'd2, 4'b0000}), .q(t_q));

  task automatic chk(input bit ok, input string what);
    checks++;
    if (!ok) begin errors++; if (errors < 40) $display("FAIL %s", what); end
  endtask

  function automatic logic [W-1:0] rand_w();
    logic [127:0] r;
    r = {$urandom, $urandom, $urandom, $urandom};
    return r[W-1:0];
  endfunction

  initial begin
    logic [7:0] trace_d [6];
    rst = 1'b1; load = 1'b0; shift_en = 1'b0; load_val = '0;
    t_rst = 1'b1; t_load = 1'b0; t_shift = 1'b0;
    @(negedge clk); @(negedge clk);
    chk(q == '0, "reset value");
    for (int c = 0; c < 5000; c++) begin
      rst      = ($urandom_range(0, 63) == 0);
      load     = ($urandom_range(0, 9) == 0);
      shift_en = $urandom_range(0, 1);
      load_val = rand_w();
      @(negedge clk);
      chk(q === exp_q, $sformatf("cycle %0d rst=%b load=%b shift=%b q=%h exp=%h", c, rst, load, shift_en, q, exp_q));
    end
    // load has priority over shift_en; rst over load
    rst = 0; load = 1; shift_en = 1; load_val = {W{1'b1}};
    @(negedge clk); chk(q == {W{1'b1}}, "load priority over shift_en");
    rst = 1; @(negedge clk); chk(q == '0, "rst priority over load");

    // Section 2.6: divisor column at iteration ends 0010_0000 -> 0000_0001
    trace_d = '{8'b0010_0000, 8'b0001_0000, 8'b0000_1000, 8'b0000_0100, 8'b0000_0010, 8'b0000_0001};
    t_rst = 0; t_load = 1;
    @(negedge clk);
    t_load = 0;
    for (int i = 0; i < 6; i++) begin
      chk(t_q == trace_d[i], $sformatf("Sec2.6 divisor after %0d shifts = %b exp %b", i, t_q, trace_d[i]));
      t_shift = 1; @(negedge clk); t_shift = 0;
    end
    $display("tb_divisor_reg (W=%0d): %0d checks, %0d errors -> %s", W, checks, errors, errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
