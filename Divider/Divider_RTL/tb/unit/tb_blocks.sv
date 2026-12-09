`timescale 1ns/1ps
// =============================================================================
// tb_blocks.sv - Level-3 unit test (Architecture Document v0.2, 4.4, Table 18)
// Expected behaviour written from Table 18 only (behavioural operators are
// used here in the testbench as the reference; the RTL may not use them).
//   reg_en      q <- 0 on rst; q <- d when en; else hold
//   mux2        y = sel ? d1 : d0
//   shr1        y = {1'b0, d[W-1:1]}
//   shl1        y = {d[W-2:0], s_in}
//   cond_inv    y = d ^ {W{inv}}
//   adder       {cout, s} = a + b + cin
//   counter     q <- 0 on rst or clr; q <- q + 1 when en
//   eq_cmp      eq = (a == b)
//   zero_detect z = (d == 0)
// Small widths are tested exhaustively, a wide one randomly.
// =============================================================================
module tb_blocks;
  localparam int WS = 4;     // small width (exhaustive)
  localparam int WL = 37;    // large odd width (random)
  int errors = 0, checks = 0;

  task automatic chk(input bit ok, input string what);
    checks++;
    if (!ok) begin errors++; if (errors < 40) $display("FAIL %s", what); end
  endtask

  // ------------------------------------------------ combinational, small
  logic          s_sel, s_inv, s_cin, s_sin;
  logic [WS-1:0] s_a, s_b;
  wire  [WS-1:0] mux_y, shr_y, shl_y, inv_y, add_s;
  wire           add_co, eq_y, z_y;

  mux2        #(.W(WS)) u_mux (.sel(s_sel), .d0(s_a), .d1(s_b), .y(mux_y));
  shr1        #(.W(WS)) u_shr (.d(s_a), .y(shr_y));
  shl1        #(.W(WS)) u_shl (.d(s_a), .s_in(s_sin), .y(shl_y));
  cond_inv    #(.W(WS)) u_inv (.inv(s_inv), .d(s_a), .y(inv_y));
  adder       #(.W(WS)) u_add (.a(s_a), .b(s_b), .cin(s_cin), .s(add_s), .cout(add_co));
  eq_cmp      #(.W(WS)) u_eq  (.a(s_a), .b(s_b), .eq(eq_y));
  zero_detect #(.W(WS)) u_z   (.d(s_a), .z(z_y));

  // ------------------------------------------------ combinational, large
  logic          l_sel, l_inv, l_cin, l_sin;
  logic [WL-1:0] l_a, l_b;
  wire  [WL-1:0] lmux_y, lshr_y, lshl_y, linv_y, ladd_s;
  wire           ladd_co, leq_y, lz_y;

  mux2        #(.W(WL)) u_lmux (.sel(l_sel), .d0(l_a), .d1(l_b), .y(lmux_y));
  shr1        #(.W(WL)) u_lshr (.d(l_a), .y(lshr_y));
  shl1        #(.W(WL)) u_lshl (.d(l_a), .s_in(l_sin), .y(lshl_y));
  cond_inv    #(.W(WL)) u_linv (.inv(l_inv), .d(l_a), .y(linv_y));
  adder       #(.W(WL)) u_ladd (.a(l_a), .b(l_b), .cin(l_cin), .s(ladd_s), .cout(ladd_co));
  eq_cmp      #(.W(WL)) u_leq  (.a(l_a), .b(l_b), .eq(leq_y));
  zero_detect #(.W(WL)) u_lz   (.d(l_a), .z(lz_y));

  // ------------------------------------------------ sequential
  logic clk = 1'b0;
  always #5 clk = ~clk;

  logic          r_rst, r_en;
  logic [WL-1:0] r_d, r_exp;
  wire  [WL-1:0] r_q;
  reg_en #(.W(WL)) u_reg (.clk(clk), .rst(r_rst), .en(r_en), .d(r_d), .q(r_q));
  always @(posedge clk)
    if (r_rst) r_exp <= '0; else if (r_en) r_exp <= r_d;

  localparam int CW = 3;     // small counter: wrap-around is exercised
  logic          c_rst, c_clr, c_en;
  logic [CW-1:0] c_exp;
  wire  [CW-1:0] c_q;
  counter #(.W(CW)) u_cnt (.clk(clk), .rst(c_rst), .clr(c_clr), .en(c_en), .q(c_q));
  always @(posedge clk)
    if (c_rst || c_clr) c_exp <= '0; else if (c_en) c_exp <= c_exp + 1'b1;

  localparam int CW2 = 6;    // counter width used for N = 32 (DD-12)
  logic           c2_clr, c2_en;
  logic [CW2-1:0] c2_exp;
  wire  [CW2-1:0] c2_q;
  counter #(.W(CW2)) u_cnt2 (.clk(clk), .rst(c_rst), .clr(c2_clr), .en(c2_en), .q(c2_q));
  always @(posedge clk)
    if (c_rst || c2_clr) c2_exp <= '0; else if (c2_en) c2_exp <= c2_exp + 1'b1;

  function automatic logic [WL-1:0] rand_l();
    logic [95:0] r;
    r = {$urandom, $urandom, $urandom};
    return r[WL-1:0];
  endfunction

  initial begin
    // ---------- small widths, exhaustive
    for (int a = 0; a < (1 << WS); a++)
      for (int b = 0; b < (1 << WS); b++)
        for (int m = 0; m < 4; m++) begin
          s_a = WS'(a); s_b = WS'(b);
          {s_sel, s_inv} = 2'(m); s_cin = m[0]; s_sin = m[1];
          #1;
          chk(mux_y == (s_sel ? s_b : s_a),                 $sformatf("mux2 sel=%b a=%h b=%h y=%h", s_sel, s_a, s_b, mux_y));
          chk(shr_y == {1'b0, s_a[WS-1:1]},                  $sformatf("shr1 d=%b y=%b", s_a, shr_y));
          chk(shl_y == {s_a[WS-2:0], s_sin},                 $sformatf("shl1 d=%b s_in=%b y=%b", s_a, s_sin, shl_y));
          chk(inv_y == (s_a ^ {WS{s_inv}}),                  $sformatf("cond_inv inv=%b d=%b y=%b", s_inv, s_a, inv_y));
          chk({add_co, add_s} == (WS+1)'(s_a) + (WS+1)'(s_b) + (WS+1)'(s_cin),
              $sformatf("adder a=%h b=%h cin=%b -> %b_%h", s_a, s_b, s_cin, add_co, add_s));
          chk(eq_y == (s_a == s_b),                          $sformatf("eq_cmp a=%h b=%h eq=%b", s_a, s_b, eq_y));
          chk(z_y  == (s_a == '0),                           $sformatf("zero_detect d=%h z=%b", s_a, z_y));
        end

    // ---------- large width, random + corners
    for (int i = 0; i < 20000; i++) begin
      case (i)
        0: begin l_a = '0;  l_b = '0;  end
        1: begin l_a = '1;  l_b = '1;  end
        2: begin l_a = '1;  l_b = '0;  end
        3: begin l_a = '0;  l_b = '1;  end
        default: begin l_a = rand_l(); l_b = ($urandom_range(0, 9) == 0) ? l_a : rand_l(); end
      endcase
      l_sel = $urandom_range(0, 1); l_inv = $urandom_range(0, 1);
      l_cin = $urandom_range(0, 1); l_sin = $urandom_range(0, 1);
      #1;
      chk(lmux_y == (l_sel ? l_b : l_a),                  "mux2 W=37");
      chk(lshr_y == {1'b0, l_a[WL-1:1]},                  "shr1 W=37");
      chk(lshl_y == {l_a[WL-2:0], l_sin},                 "shl1 W=37");
      chk(linv_y == (l_a ^ {WL{l_inv}}),                  "cond_inv W=37");
      chk({ladd_co, ladd_s} == (WL+1)'(l_a) + (WL+1)'(l_b) + (WL+1)'(l_cin),
          $sformatf("adder W=37 a=%h b=%h cin=%b -> %b_%h", l_a, l_b, l_cin, ladd_co, ladd_s));
      chk(leq_y == (l_a == l_b),                          "eq_cmp W=37");
      chk(lz_y  == (l_a == '0),                           "zero_detect W=37");
    end

    // ---------- sequential: reg_en and counter
    r_rst = 1'b1; r_en = 1'b0; r_d = '0;
    c_rst = 1'b1; c_clr = 1'b0; c_en = 1'b0; c2_clr = 1'b0; c2_en = 1'b0;
    @(negedge clk); @(negedge clk);
    for (int c = 0; c < 3000; c++) begin
      r_rst  = ($urandom_range(0, 31) == 0);
      r_en   = $urandom_range(0, 1);
      r_d    = rand_l();
      c_rst  = ($urandom_range(0, 63) == 0);
      c_clr  = ($urandom_range(0, 15) == 0);
      c_en   = ($urandom_range(0, 3) != 0);
      c2_clr = ($urandom_range(0, 79) == 0);
      c2_en  = ($urandom_range(0, 3) != 0);
      @(negedge clk);
      chk(r_q  === r_exp,  $sformatf("reg_en cycle %0d q=%h exp=%h", c, r_q, r_exp));
      chk(c_q  === c_exp,  $sformatf("counter W=3 cycle %0d q=%0d exp=%0d", c, c_q, c_exp));
      chk(c2_q === c2_exp, $sformatf("counter W=6 cycle %0d q=%0d exp=%0d", c, c2_q, c2_exp));
    end
    // clr has priority over en
    c_rst = 1'b0; c_clr = 1'b1; c_en = 1'b1;
    @(negedge clk);
    chk(c_q == '0, "counter clr priority over en");
    // rst has priority over en (reg_en)
    r_rst = 1'b1; r_en = 1'b1; r_d = '1;
    @(negedge clk);
    chk(r_q == '0, "reg_en rst priority over en");

    $display("tb_blocks: %0d checks, %0d errors -> %s", checks, errors, errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
