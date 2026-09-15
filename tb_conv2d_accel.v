`timescale 1ns/1ps

module tb_conv2d_accel;

    // Testbench parameters (Matching default design size)
    parameter H = 16;
    parameter W = 16;
    parameter K = 3;
    parameter OUT_H = H - K + 1;
    parameter OUT_W = W - K + 1;
    
    reg clk;
    reg rst;
    
    // Bus signals
    reg         wr_en;
    reg  [15:0] wr_addr;
    reg  [7:0]  wr_data;
    wire        wr_ready;
    
    reg         rd_en;
    reg  [15:0] rd_addr;
    wire [7:0]  rd_data;
    wire        rd_valid;

    // Local arrays to hold Python output data
    reg [7:0] input_mem [0:H*W-1];
    reg [7:0] kernel_mem [0:K*K-1];
    reg [7:0] expected_out [0:OUT_H*OUT_W-1];

    // Instantiate Unit Under Test (UUT)
    conv2d_accel uut (
        .clk(clk),
        .rst(rst),
        .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data), .wr_ready(wr_ready),
        .rd_en(rd_en), .rd_addr(rd_addr), .rd_data(rd_data), .rd_valid(rd_valid)
    );

    // Clock Generation (100MHz)
    always #5 clk = ~clk;

    // Bus Write Task
    task bus_write(input [15:0] addr, input [7:0] data);
    begin
        @(posedge clk);
        wr_en   <= 1;
        wr_addr <= addr;
        wr_data <= data;
        @(posedge clk);
        wr_en   <= 0;
        wait(wr_ready == 1'b1);
    end
    endtask

    // Bus Read Task
    task bus_read(input [15:0] addr, output [7:0] data);
    begin
        @(posedge clk);
        rd_en   <= 1;
        rd_addr <= addr;
        @(posedge clk);
        rd_en   <= 0;
        wait(rd_valid == 1'b1);
        data = rd_data;
    end
    endtask

    integer i, errors;
    reg [7:0] read_val;

    initial begin
        // Initialize Signals
        clk = 0; rst = 1;
        wr_en = 0; rd_en = 0;
        wr_addr = 0; wr_data = 0; rd_addr = 0;
        errors = 0;

        // 1. Load Data generated from Python
        $readmemh("input_feature_map.txt", input_mem);
        $readmemh("kernel.txt", kernel_mem);
        $readmemh("expected_output.txt", expected_out);

        // Reset
        #20 rst = 0;

        // 2. Write Input Map to SRAM
        $display("Loading Input Map...");
        for (i = 0; i < H*W; i = i + 1) begin
            bus_write(16'h0000 + i, input_mem[i]);
        end

        // 3. Write Kernel to SRAM
        $display("Loading Kernel...");
        for (i = 0; i < K*K; i = i + 1) begin
            bus_write(16'h0100 + i, kernel_mem[i]);
        end

        // 4. Start Convolution
        $display("Starting Convolution Engine...");
        bus_write(16'h1000, 8'h01);

        // 5. Poll Status Register until Done
        read_val = 0;
        while (read_val != 8'h01) begin
            bus_read(16'h1004, read_val);
        end
        $display("Convolution Complete!");

// 6. Verify Output and Print All Results
        $display("========================================");
        $display("        OUTPUT VERIFICATION LOG         ");
        $display("========================================");
        
        for (i = 0; i < OUT_H*OUT_W; i = i + 1) begin
            bus_read(16'h2000 + i, read_val);
            
            // Print every single index, its expected value, and the hardware's output
            if (read_val === expected_out[i]) begin
                $display("[PASS] Index %3d: Expected %h | Got %h", i, expected_out[i], read_val);
            end else begin
                $display("[FAIL] Index %3d: Expected %h | Got %h  <--- ERROR", i, expected_out[i], read_val);
                errors = errors + 1;
            end
        end

        // 7. Report Final Status
        if (errors == 0) begin
            $display("========================================");
            $display("       ALL 196 TESTS PASSED!            ");
            $display("========================================");
        end else begin
            $display("========================================");
            $display(" TEST FAILED with %0d errors.           ", errors);
            $display("========================================");
        end

        $finish; // <-- CRITICAL: Tells Vivado the simulation is done!
    end // <-- Closes the "initial begin" block
endmodule