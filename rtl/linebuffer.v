// history[0] is the last accepted pixel. Shift only on an input transaction.
module linebuffer(
    input clk, input rst, input start, input accept, input [7:0] pixel,
    output reg [71:0] window, output reg valid
);
    reg [7:0] history [0:57];
    reg [4:0] row, col;
    integer i;
    always @(posedge clk) begin
        if (rst || start) begin
            row <= 0;
            col <= 0;
            valid <= 0;
        end else begin
            valid <= accept && row >= 2 && col >= 2;
            if (accept) begin
                for (i=57; i>0; i=i-1)
                    history[i] <= history[i-1];
                history[0] <= pixel;
                // LSB byte = top left. Old history is fully replaced by first valid window.
                window <= {pixel,history[0],history[1],
                           history[27],history[28],history[29],
                           history[55],history[56],history[57]};
                if (col == 27) begin
                    col <= 0;
                    row <= row + 1'b1;
                end else col <= col + 1'b1;
            end
        end
    end
endmodule
