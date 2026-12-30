`timescale 1ns/1ns
module fetch_instr_test();

reg clk,rst_n;
wire [31:0] instr;
fetch_instr_datapath fd(clk,rst_n,instr);

initial rst_n = 0;
always #5 rst_n = 1;
initial clk = 1;
always #5 clk = ~clk;

initial begin
    $dumpfile("fd.vcd");
    $dumpvars(0,fetch_instr_test);
    #100 $finish;
end
endmodule