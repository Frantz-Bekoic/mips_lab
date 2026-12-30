`timescale 1ns/1ns
module mips_test();
reg clk, rst_n;
integer i;

mips m1(clk, rst_n);

initial begin
    rst_n = 0;
    #5 rst_n = 1;
end

initial clk = 1;
always #5 clk = ~clk;

// 每个时钟上升沿打印当前指令执行情况
/*always @(posedge clk) begin
    if (rst_n) begin
        $display("t=%3t | PC=%h | Instr=%h | we=%b | rd=%2d | wd=%h | J=%b Jr=%b Link=%b",$time, m1.PC, m1.Instr, m1.RegWrite, m1.RegWrA, m1.RegWrD, m1.Jump, m1.Jr, m1.Link);
    end
end*/

initial begin
    $dumpfile("exr.vcd");
    $dumpvars(0, mips_test);

    #300; // 足够跑完所有 R 型指令并观察 jalr -> jr -> j begin 循环

    // 仿真结束前打印寄存器堆最终值
    $display("\n--- Register File Dump ---");
    /*for (i = 0; i < 32; i = i + 1) begin
        $display("$%2d = %h", i, (i == 0) ? 32'h0 : m1.rf.rf[i]);
    end*/

    $finish;
end
endmodule