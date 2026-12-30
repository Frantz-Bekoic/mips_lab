`timescale 1ns/1ns
module mips_test();
reg clk,rst_n;
integer i;

mips m1(clk,rst_n);

initial begin
    rst_n=0;
    #5 rst_n=1;
end

initial clk=1;
always #5 clk = ~clk;

initial begin
    $dumpfile("imips.vcd");
    $dumpvars(0, mips_test);

    #200 $finish;
end
endmodule