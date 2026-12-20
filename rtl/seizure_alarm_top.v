`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:32:34
// Design Name: 
// Module Name: seizure_alarm_top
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

module seizure_alarm_top #(
    parameter integer CLK_FREQ  = 100_000_000,
    parameter integer BAUD_RATE = 115200,
    parameter integer PERSIST_M = 5,
    parameter integer PERSIST_N = 3,
    parameter [31:0]  DEFAULT_THRESHOLD = 32'd2000,
    parameter integer COOLDOWN_WINDOWS  = 10
)(
    input  wire        clk,
    input  wire        rst_n,           
    input  wire        window_valid,      
    input  wire        history_clear,      
    input  wire        classifier_positive,  
    input  wire [31:0] ssi_scaled,          
    input  wire        threshold_write,       
    input  wire [31:0] threshold_data,
    output wire        alarm,
    output wire        alarm_led,
    output wire        uart_tx_pin,
    output wire        uart_busy,
    output wire [1:0]  fsm_state,
    output wire        dbg_persist,
    output wire        dbg_cross_valid,
    output wire        dbg_gate_pass
);
    wire rst = ~rst_n;

    reg        cls_q, valid_q;
    reg [31:0] ssi_q;
    always @(posedge clk) begin
        if (rst) begin
            cls_q <= 1'b0; valid_q <= 1'b0; ssi_q <= 32'd0;
        end else begin
            cls_q <= classifier_positive;
            valid_q <= window_valid;
            ssi_q <= ssi_scaled;
        end
    end

    wire persist;
    persistence_filter #(.M(PERSIST_M), .N(PERSIST_N)) u_persist (
        .clk(clk), .rst(rst),
        .window_valid(window_valid), .history_clear(history_clear),
        .classifier_positive(classifier_positive),
        .persistence_positive(persist));

    wire cross_valid, gate_pass;
    cross_validation_gate #(.DEFAULT_THRESHOLD(DEFAULT_THRESHOLD)) u_gate (
        .clk(clk), .rst_n(rst_n),
        .classifier_alarm(cls_q), .persistence_pass(persist),
        .ssi_scaled(ssi_q), .feature_valid(valid_q),
        .threshold_write(threshold_write), .threshold_data(threshold_data),
        .cross_valid(cross_valid), .gate_pass(gate_pass));

    alarm_decision_fsm #(.COOLDOWN_WINDOWS(COOLDOWN_WINDOWS)) u_fsm (
        .clk(clk), .reset(rst),
        .window_valid(cross_valid), .gate_pass(gate_pass),
        .alarm(alarm), .state(fsm_state));

    assign alarm_led = alarm;

    alarm_uart_reporter #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) u_uart (
        .clk(clk), .rst(rst), .alarm_event(alarm),
        .uart_tx_pin(uart_tx_pin), .uart_busy(uart_busy));

    assign dbg_persist     = persist;
    assign dbg_cross_valid = cross_valid;
    assign dbg_gate_pass   = gate_pass;
endmodule
