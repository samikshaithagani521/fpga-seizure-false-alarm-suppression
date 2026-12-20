`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:26:56
// Design Name: 
// Module Name: alarm_decision_fsm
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
module alarm_decision_fsm #(
    parameter integer COOLDOWN_WINDOWS = 10
)(
    input  wire clk,
    input  wire reset,          
    input  wire window_valid,   
    input  wire gate_pass,      
    output wire alarm,
    output reg [1:0] state
);
    localparam [1:0] IDLE            = 2'b00;
    localparam [1:0] CANDIDATE       = 2'b01;
    localparam [1:0] CONFIRMED_ALARM = 2'b10;
    localparam [1:0] COOLDOWN        = 2'b11;

    reg [15:0] cooldown_count;
    assign alarm = (state == CONFIRMED_ALARM);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state          <= IDLE;
            cooldown_count <= 16'd0;
        end else begin
            case (state)
                IDLE: begin
                    cooldown_count <= 16'd0;
                    if (window_valid && gate_pass)
                        state <= CANDIDATE;
                end
                CANDIDATE: begin
                    if (window_valid) begin
                        if (gate_pass) state <= CONFIRMED_ALARM;
                        else           state <= IDLE;
                    end
                end

                // Alarm stays high until the next valid window
                CONFIRMED_ALARM: begin
                    if (window_valid) begin
                        state          <= COOLDOWN;
                        cooldown_count <= 16'd0;
                    end
                end
                COOLDOWN: begin
                    if (window_valid) begin
                        if (cooldown_count >= COOLDOWN_WINDOWS - 1) begin
                            state          <= IDLE;
                            cooldown_count <= 16'd0;
                        end else
                            cooldown_count <= cooldown_count + 16'd1;
                    end
                end

                default: begin
                    state          <= IDLE;
                    cooldown_count <= 16'd0;
                end
            endcase
        end
    end
endmodule
