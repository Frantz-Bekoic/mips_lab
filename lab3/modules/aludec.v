`include "mips_para.v"
module aludec(input  [5:0] op_i,input [5:0] funct_i,output reg[3:0] aluop);
    always@(op_i) begin
        case(op_i)
           `ADDI: aluop <= `alu_add;
           default: aluop <= 4'bx;
        endcase
    end
   
endmodule