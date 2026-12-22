// Row-major 26x26 stream, four channels, stride two. Stalls preserve position.
module maxpool2x2(
    input clk, input rst, input start, input valid_in, input [31:0] data_in,
    output reg valid_out, output [31:0] data_out
);
    reg [4:0] col;
    reg odd_row;
    reg [31:0] left;
    function [7:0] larger;
        input [7:0] a,b;
        begin larger = a > b ? a : b; end
    endfunction
    always @(posedge clk) begin
        if (rst || start) begin
            col <= 0;
            odd_row <= 0;
            valid_out <= 0;
        end else begin
            valid_out <= valid_in && odd_row && col[0];
            if (valid_in) begin
                left <= data_in;
                if (col == 25) begin
                    col <= 0;
                    odd_row <= !odd_row;
                end else col <= col + 1'b1;
            end
        end
    end
    genvar c;
    generate for (c=0; c<4; c=c+1) begin: channels
        reg [7:0] previous [0:12];
        reg [7:0] result;
        wire [7:0] pair_max;
        assign pair_max = larger(left[8*c +: 8],data_in[8*c +: 8]);
        always @(posedge clk) begin
            if (valid_in && col[0]) begin
                if (!odd_row) previous[col[4:1]] <= pair_max;
                else result <= larger(previous[col[4:1]], pair_max);
            end
        end
        assign data_out[8*c +: 8] = result;
    end endgenerate
endmodule
