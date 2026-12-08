`default_nettype none

module psm_l_wide_fifo (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        clear,
    input  wire [1:0]  push_words,
    input  wire [63:0] push_data,
    input  wire [1:0]  pop_words,
    output wire [63:0] pop_data,
    output logic [2:0] level
);
    logic [31:0] words [4];
    logic [1:0] wr_ptr, rd_ptr;
    wire [1:0] wr_next = wr_ptr + 2'd1;
    wire [1:0] rd_next = rd_ptr + 2'd1;
    wire [2:0] room = 3'd4 - level;
    wire [1:0] push = (3'(push_words) <= room) ? push_words : 2'd0;
    wire [1:0] pop = (3'(pop_words) <= level) ? pop_words : 2'd0;

    assign pop_data = {words[rd_next], words[rd_ptr]};

    always_ff @(posedge clk) begin
        if (rst_n && !clear) begin
            if (push != 0)
                words[wr_ptr] <= push_data[31:0];
            if (push == 2)
                words[wr_next] <= push_data[63:32];
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= '0;
            rd_ptr <= '0;
            level  <= '0;
        end else if (clear) begin
            wr_ptr <= '0;
            rd_ptr <= '0;
            level  <= '0;
        end else begin
            wr_ptr <= wr_ptr + push;
            rd_ptr <= rd_ptr + pop;
            level  <= level + 3'(push) - 3'(pop);
        end
    end
endmodule

`default_nettype wire
