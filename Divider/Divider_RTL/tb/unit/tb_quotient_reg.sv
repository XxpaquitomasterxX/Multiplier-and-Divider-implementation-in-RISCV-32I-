`timescale 1ns/1ps
// =============================================================================
// tb_quotient_reg.sv - Level-2 unit test (Architecture Document v0.2, 4.3.3)
// Reference written from the document equation (Table 15):
//   next = rst ? '0 : load ? (fill ? '1 : '0) : shift_en ? {q[W-2:0], bit_in} : q;
// Also replays the quotient bits of the Section 2.6 trace (N = 4: 0,0,0,1,1 -> 0011).
// =============================================================================
module tb_quotient_reg;
  parameter int W = 32;
  int errors = 0, checks = 0;

  logic         clk = 1'b0, rst, load, fill, shift_en, bit_in;
  logic [W-1:0] exp_q;
  wire  [W-1:0] q;
  always #5 clk = ~clk;

  quotient_reg #(.W(W)) dut (.clk(clk), .rst(rst), .load(load), .fill(fill),
                             .shift_en(shift_en), .bit_in(bit_in), .q(q));

  always @(posedge clk)
    exp_q <= rst ? '0 : load ? (fill ? '1 : '0) : shift_en ? {exp_q[W-2:0], bit_in} : exp_q;

  logic       t_load, t_shift, t_bit;
  wire  [3:0] t_q;
  quotient_reg #(.W(4)) dut4 (.clk(clk), .rst(1'b0), .load(t_load), .fill(1'b0),
                              .shift_en(t_shift), .bit_in(t_bit), .q(t_q));

  task automatic chk(input bit ok, input string what);
    checks++;
    if (!ok) begin errors++; if (errors < 40) $display("FAIL %s", what); end
  endtask

  initial begin
    logic [4:0] bits;
    rst = 1'b1; load = 0; fill = 0; shift_en = 0; bit_in = 0;
    t_load = 0; t_shift = 0; t_bit = 0;
    @(negedge clk); @(negedge clk);
    chk(q == '0, "reset value");
    for (int c = 0; c < 5000; c++) begin
      rst      = ($urandom_range(0, 63) == 0);
      load     = ($urandom_range(0, 9) == 0);
      fill     = $urandom_range(0, 1);
      shift_en = $urandom_range(0, 1);
      bit_in   = $urandom_range(0, 1);
      @(negedge clk);
      chk(q === exp_q, $sformatf("cycle %0d rst=%b load=%b fill=%b sh=%b bit=%b q=%h exp=%h",
                                 c, rst, load, fill, shift_en, bit_in, q, exp_q));
    end
    rst = 0; load = 1; fill = 1; shift_en = 1; bit_in = 0;
    @(negedge clk); chk(q == '1, "load fill=1 -> all ones (priority over shift)");
    fill = 0; @(negedge clk); chk(q == '0, "load fill=0 -> zero");

    // Section 2.6: N + 1 = 5 quotient bits 0,0,0,1,1 -> 0011 (first bit falls off)
    bits = 5'b00011;
    t_load = 1; @(negedge clk); t_load = 0;
    for (int i = 4; i >= 0; i--) begin
      t_bit = bits[i]; t_shift = 1; @(negedge clk);
    end
    t_shift = 0;
    chk(t_q == 4'b0011, $sformatf("Sec2.6 quotient = %b exp 0011", t_q));
    $display("tb_quotient_reg (W=%0d): %0d checks, %0d errors -> %s", W, checks, errors, errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
