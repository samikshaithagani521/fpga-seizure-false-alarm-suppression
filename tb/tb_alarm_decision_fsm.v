`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:36:45
// Design Name: 
// Module Name: tb_alarm_decision_fsm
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
`timescale 1ns / 1ps
module tb_alarm_decision_fsm;
    reg clk, reset, window_valid, gate_pass;
    wire alarm;
    wire [1:0] state;

    localparam [1:0] IDLE = 2'b00, CANDIDATE = 2'b01, CONFIRMED = 2'b10, COOLDOWN = 2'b11;
    integer tests_passed, tests_failed;
    alarm_decision_fsm #(.COOLDOWN_WINDOWS(3)) dut (
        .clk(clk), .reset(reset),
        .window_valid(window_valid), .gate_pass(gate_pass),
        .alarm(alarm), .state(state));

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task apply_window;
        input v, p;
        begin
            @(negedge clk);
            window_valid = v;
            gate_pass    = p;
            @(posedge clk); #1;
            window_valid = 1'b0;
            gate_pass    = 1'b0;
        end
    endtask

    task check_result;
        input [1:0] expected_state;
        input       expected_alarm;
        begin
            if ((state !== expected_state) || (alarm !== expected_alarm)) begin
                tests_failed = tests_failed + 1;
                $display("FAIL at %0t: state got=%b exp=%b, alarm got=%b exp=%b",
                         $time, state, expected_state, alarm, expected_alarm);
            end else begin
                tests_passed = tests_passed + 1;
                $display("PASS at %0t: state=%b alarm=%b", $time, state, alarm);
            end
        end
    endtask

    initial begin
        reset = 1'b1; window_valid = 0; gate_pass = 0;
        tests_passed = 0; tests_failed = 0;

        repeat (2) @(negedge clk); #1;
        check_result(IDLE, 0);                       // 1  reset -> IDLE
        reset = 1'b0;

        apply_window(1,1); check_result(CANDIDATE, 0);   // 2  first pass
        apply_window(1,0); check_result(IDLE, 0);        // 3  second rejected -> cancel
        apply_window(1,1); check_result(CANDIDATE, 0);   // 4  first pass again
        apply_window(1,1); check_result(CONFIRMED, 1);   // 5  second pass -> alarm
        apply_window(1,0); check_result(COOLDOWN, 0);    // 6  alarm ends next window
        apply_window(1,1); check_result(COOLDOWN, 0);    // 7  cooldown 1
        apply_window(1,1); check_result(COOLDOWN, 0);    // 8  cooldown 2
        apply_window(1,1); check_result(IDLE, 0);        // 9  cooldown 3 -> IDLE
        apply_window(1,1); check_result(CANDIDATE, 0);   // 10 new sequence
        apply_window(1,1); check_result(CONFIRMED, 1);   // 11
        apply_window(1,0); check_result(COOLDOWN, 0);    // 12

        @(negedge clk); reset = 1'b1; #1;
        check_result(IDLE, 0);                          
        @(negedge clk); reset = 1'b0;

        apply_window(1,0); check_result(IDLE, 0);      
        apply_window(0,1); check_result(IDLE, 0);      

        $display("Tests passed: %0d  failed: %0d", tests_passed, tests_failed);
        if (tests_failed == 0) $display("ALL FSM TESTS PASSED");
        else                   $fatal(1, "FSM TESTBENCH FAILED");
        $finish;
    end
endmodule