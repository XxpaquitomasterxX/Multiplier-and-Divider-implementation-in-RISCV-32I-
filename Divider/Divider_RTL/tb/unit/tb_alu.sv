`timescale 1ns/1ps
// =============================================================================
// tb_alu.sv - Level-2 unit test (Architecture Document v0.2, 4.3.4, Table 16)
// Reference written from the document:
//   b_eff = b ^ {W{sub}};  {cout, y} = a + b_eff + sub
//   sub = 1 -> y = a - b (mod 2^W) ; sub = 0 -> y = a + b (mod 2^W)
// Exhaustive for W = 8, random + corners for W = 64. Also replays the ALU y
// column of the Section 2.6 trace (W = 8).
// =============================================================================
module tb_alu;
  localparam int WS = 8;
  localparam int WL = 64;
  int errors = 0, checks = 0;

  logic [WS-1:0] sa, sb;  logic ssub;  wire [WS-1:0] sy;  wire sco;
  logic [WL-1:0] la, lb;  logic lsub;  wire [WL-1:0] ly;  wire lco;

  alu #(.W(WS)) dut_s (.a(sa), .b(sb), .sub(ssub), .y(sy), .cout(sco));
  alu #(.W(WL)) dut_l (.a(la), .b(lb), .sub(lsub), .y(ly), .cout(lco));

  task automatic chk(input bit ok, input string what);
    checks++;
    if (!ok) begin errors++; if (errors < 40) $display("FAIL %s", what); end
  endtask

  initial begin
    logic [WS:0] es;
    logic [WL:0] el;
    // ---- exhaustive W = 8
    for (int a = 0; a < 256; a++)
      for (int b = 0; b < 256; b++)
        for (int s = 0; s < 2; s++) begin
          sa = 8'(a); sb = 8'(b); ssub = s[0];
          #1;
          es = 9'(sa) + 9'(sb ^ {WS{ssub}}) + 9'(ssub);
          chk({sco, sy} == es, $sformatf("W=8 a=%h b=%h sub=%b -> %b_%h exp %b_%h", sa, sb, ssub, sco, sy, es[WS], es[WS-1:0]));
          chk(sy == (ssub ? sa - sb : sa + sb), $sformatf("W=8 arithmetic a=%h b=%h sub=%b", sa, sb, ssub));
        end
    // ---- random + corners W = 64
    for (int i = 0; i < 50000; i++) begin
      case (i)
        0: begin la = '0; lb = '0; end
        1: begin la = '1; lb = '1; end
        2: begin la = '0; lb = '1; end
        3: begin la = 64'h0000_0000_FFFF_FFFF; lb = 64'hFFFF_FFFF_0000_0000; end   // T06 first step
        4: begin la = 64'h8000_0000_0000_0000; lb = 64'h0000_0000_0000_0001; end
        default: begin la = {$urandom, $urandom}; lb = ($urandom_range(0, 7) == 0) ? la : {$urandom, $urandom}; end
      endcase
      lsub = (i < 10) ? i[0] : $urandom_range(0, 1);
      #1;
      el = 65'(la) + 65'(lb ^ {WL{lsub}}) + 65'(lsub);
      chk({lco, ly} == el, $sformatf("W=64 a=%h b=%h sub=%b -> %b_%h exp %b_%h", la, lb, lsub, lco, ly, el[WL], el[WL-1:0]));
      chk(ly == (lsub ? la - lb : la + lb), "W=64 arithmetic");
    end
    // ---- Section 2.6 ALU column (R - D in RUN, R + D in RESTORE), N = 4
    sa = 8'b0000_0111; sb = 8'b0010_0000; ssub = 1; #1;
    chk(sy == 8'b1110_0111 && sy[7] == 1'b1, "Sec2.6 iter0 RUN: 0000_0111 - 0010_0000 = 1110_0111, neg=1");
    sa = 8'b1110_0111; ssub = 0; #1;
    chk(sy == 8'b0000_0111, "Sec2.6 iter0 RESTORE: add-back = 0000_0111");
    sa = 8'b0000_0111; sb = 8'b0000_0100; ssub = 1; #1;
    chk(sy == 8'b0000_0011 && sy[7] == 1'b0, "Sec2.6 iter3 RUN: 0000_0011, neg=0");
    $display("tb_alu: %0d checks, %0d errors -> %s", checks, errors, errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
