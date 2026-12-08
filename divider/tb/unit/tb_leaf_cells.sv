`timescale 1ns/1ps
// =============================================================================
// tb_leaf_cells.sv - Level-4 unit test (Architecture Document v0.2, 4.5, Table 19)
// Expected behaviour written from Table 19 only:
//   full_adder : s = a ^ b ^ cin ; cout = (a & b) | (cin & (a ^ b))  -> checked
//                against the arithmetic meaning a + b + cin = {cout, s}
//   dff_en     : if (rst) q <= 0; else if (en) q <= d;
//   mux2_bit   : y = sel ? d1 : d0
// =============================================================================
module tb_leaf_cells;
  int errors = 0, checks = 0;

  // ---------------- full_adder (exhaustive)
  logic fa_a, fa_b, fa_cin;
  wire  fa_s, fa_cout;
  full_adder u_fa (.a(fa_a), .b(fa_b), .cin(fa_cin), .s(fa_s), .cout(fa_cout));

  // ---------------- mux2_bit (exhaustive)
  logic mx_sel, mx_d0, mx_d1;
  wire  mx_y;
  mux2_bit u_mx (.sel(mx_sel), .d0(mx_d0), .d1(mx_d1), .y(mx_y));

  // ---------------- dff_en (random sequence vs model)
  logic clk = 1'b0, ff_rst, ff_en, ff_d;
  wire  ff_q;
  logic ff_exp;
  dff_en u_ff (.clk(clk), .rst(ff_rst), .en(ff_en), .d(ff_d), .q(ff_q));
  always #5 clk = ~clk;
  always @(posedge clk) begin
    if (ff_rst)     ff_exp <= 1'b0;
    else if (ff_en) ff_exp <= ff_d;
  end

  task automatic chk(input bit ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end
  endtask

  initial begin
    for (int i = 0; i < 8; i++) begin
      {fa_a, fa_b, fa_cin} = 3'(i);
      #1;
      chk({fa_cout, fa_s} == 2'(fa_a) + 2'(fa_b) + 2'(fa_cin),
          $sformatf("full_adder a=%b b=%b cin=%b -> s=%b cout=%b", fa_a, fa_b, fa_cin, fa_s, fa_cout));
    end
    for (int i = 0; i < 8; i++) begin
      {mx_sel, mx_d0, mx_d1} = 3'(i);
      #1;
      chk(mx_y == (mx_sel ? mx_d1 : mx_d0),
          $sformatf("mux2_bit sel=%b d0=%b d1=%b -> y=%b", mx_sel, mx_d0, mx_d1, mx_y));
    end
    // dff_en: reset first, then random rst/en/d
    ff_rst = 1'b1; ff_en = 1'b0; ff_d = 1'b0;
    @(negedge clk); @(negedge clk);
    for (int c = 0; c < 400; c++) begin
      ff_rst = ($urandom_range(0, 15) == 0);
      ff_en  = $urandom_range(0, 1);
      ff_d   = $urandom_range(0, 1);
      @(negedge clk);
      chk(ff_q === ff_exp, $sformatf("dff_en cycle %0d q=%b exp=%b", c, ff_q, ff_exp));
    end
    $display("tb_leaf_cells: %0d checks, %0d errors -> %s", checks, errors, errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
