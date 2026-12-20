`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 15:26:05
// Design Name: 
// Module Name: cross_validation_gate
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
module cross_validation_gate #(
    parameter FEATURE_WIDTH = 32,
    parameter THRESH_WIDTH  = 32,
    parameter DEFAULT_THRESHOLD = 32'd2000
)(
    input  wire clk,
    input  wire rst_n,

    input  wire classifier_alarm,
    input  wire persistence_pass,

    input  wire [FEATURE_WIDTH-1:0] ssi_scaled,
    input  wire feature_valid,

    input  wire threshold_write,
    input  wire [THRESH_WIDTH-1:0] threshold_data,

    output reg cross_valid,
    output reg gate_pass
);

    reg [THRESH_WIDTH-1:0] ssi_threshold;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            ssi_threshold <= DEFAULT_THRESHOLD;
        else if (threshold_write)
            ssi_threshold <= threshold_data;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cross_valid <= 1'b0;
            gate_pass   <= 1'b0;
        end
        else begin
            cross_valid <= 1'b0;
            gate_pass   <= 1'b0;

            if (feature_valid) begin
                cross_valid <= 1'b1;

                if (classifier_alarm &&
                    persistence_pass &&
                    (ssi_scaled >= ssi_threshold))
                    gate_pass <= 1'b1;
            end
        end
    end

endmodule

