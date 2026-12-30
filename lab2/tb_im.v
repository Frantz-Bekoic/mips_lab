`timescale 1ns/1ns
module im_test();
reg rst,clk;
wire [31:0] pcnext;
wire [31:0] pc;

wire [31:0] instr;

assign pcnext = pc+4;
pc pc1(clk,rst,pcnext,pc);
imem im1(pc,instr);

initial begin
    rst=1;
    #5 rst=0;
    #5 rst=1;
end

initial clk=0;
always #5 clk=~clk;

initial begin
    $dumpfile("im.vcd");
    $dumpvars(0,im_test);
    #100 $finish;
end
endmodule
