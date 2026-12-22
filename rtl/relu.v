// Fused ReLU and unsigned 8-bit requantization.
module relu(input signed [31:0] data_in, output [7:0] data_out);
    assign data_out = data_in[31] ? 8'd0 :
                      (|data_in[30:16]) ? 8'd255 : data_in[15:8];
endmodule
