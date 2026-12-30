module fetch_instr_datapath(input clk, input rst_n,output [31:0] instr);

wire [31:0] pc,pcnext;
pc p1(clk,  rst_n,pcnext,pc);
imem m1(pc,instr);
assign pcnext = pc + 4;

endmodule