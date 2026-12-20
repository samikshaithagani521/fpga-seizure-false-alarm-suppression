`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:33:59
// Design Name: 
// Module Name: tb_cross_validation_gate
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module tb_cross_validation_gate;

reg clk = 0;
    always #5 clk = ~clk;

reg rst_n = 0;
    reg classifier_alarm = 0;
    reg persistence_pass = 0;
    reg [31:0] ssi_scaled = 0;
    reg feature_valid = 0;
    reg threshold_write = 0;
    reg [31:0] threshold_data = 0;

wire cross_valid;
    wire gate_pass;

    integer tests_passed = 0;

cross_validation_gate #(
        .FEATURE_WIDTH(32),
        .THRESH_WIDTH(32),
        .DEFAULT_THRESHOLD(32'd2000)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .classifier_alarm(classifier_alarm),
        .persistence_pass(persistence_pass),
        .ssi_scaled(ssi_scaled),
        .feature_valid(feature_valid),
        .threshold_write(threshold_write),
        .threshold_data(threshold_data),
        .cross_valid(cross_valid),
        .gate_pass(gate_pass)
    );

// Apply one EEG-window result and check its outputs
    task check_window;
        input cls;
        input persist;
        input valid;
        input [31:0] ssi;
        input expected_valid;
        input expected_pass;
        begin
            @(negedge clk);
            classifier_alarm = cls;
            persistence_pass = persist;
            feature_valid = valid;
            ssi_scaled = ssi;

@(posedge clk);
            #1;

if (cross_valid !== expected_valid ||
                gate_pass !== expected_pass) begin
                $display("FAIL: cls=%b persist=%b valid=%b SSI=%d",
                         cls, persist, valid, ssi);
                $display("Expected valid=%b pass=%b; Got valid=%b pass=%b",
                         expected_valid, expected_pass,
                         cross_valid, gate_pass);
                $fatal(1, "Test failed");
            end
            else begin
                tests_passed = tests_passed + 1;
                $display("PASS: SSI=%d valid=%b gate_pass=%b",
                         ssi, cross_valid, gate_pass);
            end
        end
    endtask

    task write_threshold;
        input [31:0] new_threshold;
        begin
            @(negedge clk);
            threshold_data = new_threshold;
            threshold_write = 1'b1;

@(negedge clk);
            threshold_write = 1'b0;
        end
    endtask

initial begin
        $display("Starting Cross-Validation Gate tests");

        repeat (2) @(negedge clk);
        rst_n = 1'b1;

// Default threshold = 2000
        // Test 1: all conditions pass
        check_window(1, 1, 1, 2500, 1, 1);

// Test 2: SSI below threshold
        check_window(1, 1, 1, 1500, 1, 0);

// Test 3: classifier rejects
        check_window(0, 1, 1, 2500, 1, 0);

// Test 4: persistence filter rejects
        check_window(1, 0, 1, 2500, 1, 0);

// Test 5: no valid EEG window
        check_window(1, 1, 0, 2500, 0, 0);

// Test 6: exactly at threshold passes
        check_window(1, 1, 1, 2000, 1, 1);

// Reconfigure threshold from 2000 to 3000
        write_threshold(3000);

// Test 7: old passing SSI now fails
        check_window(1, 1, 1, 2500, 1, 0);

// Test 8: new threshold is reached
        check_window(1, 1, 1, 3500, 1, 1);

$display("--------------------------------");
        $display("All %0d tests passed", tests_passed);
        $display("--------------------------------");
        $finish;
    end

endmodule
