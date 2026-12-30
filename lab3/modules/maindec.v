`include "mips_para.v"
module maindec(input  [5:0] op_i,input [5:0] funct_i,output reg RegWrite);
    always@(op_i) begin
        case(op_i)
           `ADDI: RegWrite <= 1'b1;
           default: RegWrite <= 1'b0;
        endcase
    end
   
endmodule
