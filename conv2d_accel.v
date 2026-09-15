
module conv2d_accel #(
    parameter H      = 16,
    parameter W      = 16,
    parameter K      = 3,
    parameter DATA_W = 8,
    parameter ACC_W  = 32,
    parameter ADDR_W = 16
)(
    input  wire                clk,
    input  wire                rst,

    // External bus interface
    input  wire                wr_en,
    input  wire [ADDR_W-1:0]   wr_addr,
    input  wire [DATA_W-1:0]   wr_data,
    output reg                 wr_ready,

    input  wire                rd_en,
    input  wire [ADDR_W-1:0]   rd_addr,
    output reg  [DATA_W-1:0]   rd_data,
    output reg                 rd_valid
);

    // Derived parameters
    localparam OUT_H = H - K + 1;
    localparam OUT_W = W - K + 1;

    // Address Decoding Wires
    wire is_input_addr  = (wr_addr >= 16'h0000 && wr_addr < 16'h0100);
    wire is_kernel_addr = (wr_addr >= 16'h0100 && wr_addr < 16'h1000);
    wire is_ctrl_addr   = (wr_addr == 16'h1000);
    wire is_out_addr    = (rd_addr >= 16'h2000 && rd_addr < 16'h3000);

    // Engine wires
    wire engine_start;
    wire engine_done;
    wire [$clog2(H*W)-1:0]         eng_in_rd_addr;
    wire [DATA_W-1:0]              eng_in_rd_data;
    wire [$clog2(K*K)-1:0]         eng_ker_rd_addr;
    wire [DATA_W-1:0]              eng_ker_rd_data;
    wire                           eng_out_wr_en;
    wire [$clog2(OUT_H*OUT_W)-1:0] eng_out_wr_addr;
    wire [DATA_W-1:0]              eng_out_wr_data;
    wire [DATA_W-1:0]              sram_out_rd_data;

    // Control and Status Registers
    reg start_reg;
    reg [31:0] cycle_count;
    reg busy;
    reg done_reg; // NEW: Latches the done status so the testbench can see it!

    // Pipeline registers for 1-cycle SRAM read latency
    reg rd_en_d1;
    reg [ADDR_W-1:0] rd_addr_d1;

    assign engine_start = start_reg;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            start_reg   <= 0;
            cycle_count <= 0;
            busy        <= 0;
            done_reg    <= 0; // Reset the latch
            wr_ready    <= 0;
            rd_valid    <= 0;
            rd_data     <= 0;
            rd_en_d1    <= 0;
            rd_addr_d1  <= 0;
        end else begin
            // 1-cycle auto-clear for start_reg and valid pulses
            start_reg <= 0;
            wr_ready  <= 0;
            rd_valid  <= 0;

            // 1. Pipeline the read request to wait for SRAM
            rd_en_d1   <= rd_en;
            rd_addr_d1 <= rd_addr;

            // Handle Writes
            if (wr_en) begin
                wr_ready <= 1;
                if (is_ctrl_addr && wr_data == 8'h01) begin
                    start_reg <= 1;
                    busy      <= 1;
                    cycle_count <= 0;
                    done_reg  <= 0; // Clear the latch when starting a new operation
                end
            end

            // Cycle Counter and Done Logic
            if (busy) begin
                cycle_count <= cycle_count + 1;
                if (engine_done) begin
                    busy <= 0;
                    done_reg <= 1; // LATCH the 1 so the testbench won't miss it
                end
            end

            // 2. Capture data on the NEXT cycle when SRAM data is actually ready
            if (rd_en_d1) begin
                rd_valid <= 1; 
                if (rd_addr_d1 == 16'h1004) begin
                    // Return the latched done_reg, NOT the 1-cycle engine_done pulse
                    rd_data <= done_reg ? 8'h01 : 8'h00; 
                end else if (rd_addr_d1 == 16'h1008) begin
                    rd_data <= cycle_count[7:0]; 
                end else if (rd_addr_d1 >= 16'h2000 && rd_addr_d1 < 16'h3000) begin
                    rd_data <= sram_out_rd_data; 
                end else begin
                    rd_data <= 0;
                end
            end
        end
    end

    // Instantiations 
    simple_sram #(.DEPTH(H*W), .DATA_W(DATA_W)) input_sram (
        .clk(clk),
        .wr_en(wr_en & is_input_addr),
        .wr_addr(wr_addr), 
        .wr_data(wr_data),
        .rd_addr(eng_in_rd_addr),
        .rd_data(eng_in_rd_data)
    );

    simple_sram #(.DEPTH(K*K), .DATA_W(DATA_W)) kernel_sram (
        .clk(clk),
        .wr_en(wr_en & is_kernel_addr),
        .wr_addr(wr_addr - 16'h0100), 
        .wr_data(wr_data),
        .rd_addr(eng_ker_rd_addr),
        .rd_data(eng_ker_rd_data)
    );

    simple_sram #(.DEPTH(OUT_H*OUT_W), .DATA_W(DATA_W)) output_sram (
        .clk(clk),
        .wr_en(eng_out_wr_en),
        .wr_addr(eng_out_wr_addr),
        .wr_data(eng_out_wr_data),
        .rd_addr(rd_addr - 16'h2000), 
        .rd_data(sram_out_rd_data)
    );

    conv_engine #(
        .H(H), .W(W), .K(K), .DATA_W(DATA_W), .ACC_W(ACC_W)
    ) engine (
        .clk(clk),
        .rst(rst),
        .start(engine_start),
        .input_rd_addr(eng_in_rd_addr),
        .input_rd_data(eng_in_rd_data),
        .kernel_rd_addr(eng_ker_rd_addr),
        .kernel_rd_data(eng_ker_rd_data),
        .output_wr_en(eng_out_wr_en),
        .output_wr_addr(eng_out_wr_addr),
        .output_wr_data(eng_out_wr_data),
        .done(engine_done)
    );

endmodule