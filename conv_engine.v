module conv_engine #(
    parameter H      = 8,
    parameter W      = 8,
    parameter K      = 3,
    parameter DATA_W = 8,
    parameter ACC_W  = 32
)(
    input  wire clk,
    input  wire rst,
    input  wire start,

    // Input SRAM read port
    output reg  [$clog2(H*W)-1:0]       input_rd_addr,
    input  wire signed [DATA_W-1:0]     input_rd_data,

    // Kernel SRAM read port
    output reg  [$clog2(K*K)-1:0]       kernel_rd_addr,
    input  wire signed [DATA_W-1:0]     kernel_rd_data,

    // Output SRAM write port
    output reg                          output_wr_en,
    output reg  [$clog2((H-K+1)*(W-K+1))-1:0] output_wr_addr,
    output reg  signed [DATA_W-1:0]     output_wr_data,

    output reg  done
);

    localparam IDLE   = 3'd0,
               FETCH  = 3'd1,
               MAC    = 3'd2,
               OUTPUT = 3'd3,
               DONE   = 3'd4;

    reg [2:0] state;
    reg [$clog2(H)-1:0] out_row;
    reg [$clog2(W)-1:0] out_col;
    reg [$clog2(K)-1:0] ki, kj;
    reg signed [ACC_W-1:0] acc;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state   <= IDLE;
            out_row <= 0;
            out_col <= 0;
            ki      <= 0;
            kj      <= 0;
            acc     <= 0;
        end else begin
            case (state)
                IDLE: begin
                    if (start) begin
                        state   <= FETCH;
                        out_row <= 0;
                        out_col <= 0;
                        ki      <= 0;
                        kj      <= 0;
                        acc     <= 0;
                    end
                end

                FETCH: begin
                    state <= MAC; // Wait 1 cycle for SRAM data
                end

                MAC: begin
                    // ACCUMULATE PRODUCT (Now safely forced to signed math)
                    acc <= acc + ($signed(input_rd_data) * $signed(kernel_rd_data));

                    if (kj == K - 1) begin
                        kj <= 0;
                        if (ki == K - 1) begin
                            ki <= 0;
                            state <= OUTPUT; 
                        end else begin
                            ki <= ki + 1;
                            state <= FETCH;  
                        end
                    end else begin
                        kj <= kj + 1;
                        state <= FETCH;      
                    end
                end

                OUTPUT: begin
                    acc <= 0; // Reset for next pixel
                    if (out_col == (W - K)) begin
                        out_col <= 0;
                        if (out_row == (H - K)) begin
                            state <= DONE;   
                        end else begin
                            out_row <= out_row + 1;
                            state <= FETCH;  
                        end
                    end else begin
                        out_col <= out_col + 1;
                        state <= FETCH;      
                    end
                end

                DONE: begin
                    state <= IDLE;
                end
            endcase
        end
    end

    // Combinational logic for SRAM and status signals
    always @(*) begin
        input_rd_addr  = 0;
        kernel_rd_addr = 0;
        output_wr_en   = 0;
        output_wr_addr = 0;
        output_wr_data = 0;
        done           = 0;

        case (state)
            FETCH: begin
                input_rd_addr  = (out_row + ki) * W + (out_col + kj);
                kernel_rd_addr = ki * K + kj;
            end
            OUTPUT: begin
                output_wr_en   = 1;
                output_wr_addr = out_row * (W - K + 1) + out_col;
                output_wr_data = acc[7:0]; 
            end
            DONE: begin
                done = 1;
            end
        endcase
    end
endmodule