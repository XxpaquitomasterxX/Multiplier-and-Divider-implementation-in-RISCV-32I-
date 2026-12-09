`timescale 1ns/1ps
// =============================================================================
// tb_remainder_reg.sv - Level-2 unit test (Architecture Document v0.2, 4.3.2)
// Reference written from the document equation (Table 14):
//   next = rst ? '0 : load ? load_val : we ? wr_data : q;
// =============================================================================
module tb_remainder_reg;
  parameter int W = 64;
  int errors = 0, checks = 0;

  logic         clk = 1'b0, rst, load, we;
  logic [W-1:0] load_val, wr_data, exp_q;
  wire  [W-1:0] q;
  always #5 clk = ~clk;

  remainder_reg #(.W(W)) dut (.clk(clk), .rst(rst), .load(load), .we(we),
                              .load_val(load_val), .wr_data(wr_data), .q(q));

  always @(posedge clk)
    exp_q <= rst ? '0 : load ? load_val : we ? wr_data : exp_q;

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
    rst = 1'b1; load = 1'b0; we = 1'b0; load_val = '0; wr_data = '0;
    @(negedge clk); @(negedge clk);
    chk(q == '0, "reset value");
    for (int c = 0; c < 5000; c++) begin
      rst      = ($urandom_range(0, 63) == 0);
      load     = ($urandom_range(0, 7) == 0);
      we       = $urandom_range(0, 1);
      load_val = rand_w();
      wr_data  = rand_w();
      @(negedge clk);
      chk(q === exp_q, $sformatf("cycle %0d rst=%b load=%b we=%b q=%h exp=%h", c, rst, load, we, q, exp_q));
    end
    rst = 0; load = 1; we = 1; load_val = '0; wr_data = '1;
    @(negedge clk); chk(q == '0, "load priority over we");
    load = 0; @(negedge clk); chk(q == '1, "we writes wr_data");
    we = 0; wr_data = '0; @(negedge clk); chk(q == '1, "hold when load = we = 0");
    rst = 1; load = 1; we = 1; @(negedge clk); chk(q == '0, "rst priority");
    $display("tb_remainder_reg (W=%0d): %0d checks, %0d errors -> %s", W, checks, errors, errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
