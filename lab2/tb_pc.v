`timescale 1ns/1ns
module pctest();
reg rst,clk;
wire [31:0] pcnext;
wire [31:0] pc;

assign pcnext = pc+4;
pc pc1(clk,rst,pcnext,pc);
initial begin
    rst=1;
    #5 rst=0;
    #5 rst=1;
end
initial clk=0;
always #5 clk=~clk;
initial begin
    $dumpfile("pc.vcd");
    $dumpvars(0,pctest);
    #100 $finish;
end
endmodule