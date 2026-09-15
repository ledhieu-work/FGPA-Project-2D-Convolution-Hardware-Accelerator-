module simple_sram #(
    parameter DEPTH  = 64,
    parameter DATA_W = 8
)(
    input  wire                     clk,
    input  wire                     wr_en,
    input  wire [$clog2(DEPTH)-1:0] wr_addr,
    input  wire [DATA_W-1:0]        wr_data,
    input  wire [$clog2(DEPTH)-1:0] rd_addr,
    output reg  [DATA_W-1:0]        rd_data
);

    // Memory array declaration
    reg [DATA_W-1:0] mem [0:DEPTH-1];

    always @(posedge clk) begin
        // Synchronous write
        if (wr_en) begin
            mem[wr_addr] <= wr_data;
        end
        // Synchronous read (1-cycle latency)
        rd_data <= mem[rd_addr];
    end

endmodule