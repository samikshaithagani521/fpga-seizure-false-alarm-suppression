`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:24:40
// Design Name: 
// Module Name: persistence_filter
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
module persistence_filter #(
    parameter integer M = 5,
    parameter integer N = 3
)(
    input  wire clk,
    input  wire rst,                 
    input  wire window_valid,        
    input  wire history_clear,       
    input  wire classifier_positive,
    output reg  persistence_positive
);
    reg [M-2:0] history;
    reg [M-2:0] base_hist;
    integer count, i;

    always @(*) base_hist = history_clear ? {(M-1){1'b0}} : history;

    always @(posedge clk) begin
        if (rst) begin
            history <= {(M-1){1'b0}};
            persistence_positive <= 1'b0;
        end else if (window_valid) begin
            count = classifier_positive;
            for (i = 0; i < M-1; i = i + 1)
                count = count + base_hist[i];
            persistence_positive <= (count >= N);
            history <= {base_hist[M-3:0], classifier_positive};
        end else if (history_clear) begin
            history <= {(M-1){1'b0}};
            persistence_positive <= 1'b0;
        end
    end
endmodule