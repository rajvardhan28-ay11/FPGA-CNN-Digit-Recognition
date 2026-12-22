// Four filters in parallel. Consecutive bytes are consecutive channels.
module conv3x3(
    input clk, input rst, input start, input valid_in,
    input [71:0] window, output reg valid_out, output [127:0] sums
);
    reg [31:0] kernel [0:8];
    reg [127:0] bias [0:0];
    initial begin
        $readmemh("weights/kernel.hex", kernel);
        $readmemh("weights/conv_bias.hex", bias);
    end
    always @(posedge clk)
        if (rst || start) valid_out <= 0;
        else valid_out <= valid_in;

    genvar c, t;
    generate for (c=0; c<4; c=c+1) begin: filters
        wire signed [31:0] product [0:8];
        for (t=0; t<9; t=t+1) begin: taps
            wire signed [8:0] px;
            wire signed [7:0] wt;
            assign px = {1'b0,window[8*t +: 8]};
            assign wt = kernel[t][8*c +: 8];
            assign product[t] = px * wt;
        end
        reg signed [31:0] value;
        always @(posedge clk)
            if (valid_in)
                value <= ((product[0]+product[1])+(product[2]+product[3]))
                       + ((product[4]+product[5])+(product[6]+product[7]))
                       + (product[8]+$signed(bias[0][32*c +: 32]));
        assign sums[32*c +: 32] = value;
    end endgenerate
endmodule
