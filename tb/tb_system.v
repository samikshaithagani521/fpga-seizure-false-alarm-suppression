`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.10.2026 17:59:05
// Design Name: 
// Module Name: tb_system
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

module tb_system;

    localparam integer CLK_FREQ    = 1_000_000;
    localparam integer BAUD_RATE   = 100_000;

    localparam integer WIN_CLKS    = 2000;
    localparam integer NUM_WINDOWS = 3599;

    // Input: one line per EEG window, "<classifier_pred> <ssi_scaled>",
    // made by python/run_pipeline.py. Paths are relative to the folder the
    // simulator runs in; override with +STREAM=<path> +ALARMLOG=<path>.
    reg [8*512-1:0] FILE       = "stream.txt";
    reg [8*512-1:0] ALARM_FILE = "alarm_live.txt";


    reg clk = 0;
    reg rst_n = 0;
    reg window_valid = 0;
    reg classifier_positive = 0;

    reg [31:0] ssi_scaled = 0;

    wire alarm;
    wire alarm_led;
    wire uart_tx_pin;
    wire uart_busy;

    wire d_pers;
    wire d_cv;
    wire d_gate;

    wire [1:0] fsm_state;



    seizure_alarm_top #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),

        .window_valid(window_valid),
        .history_clear(1'b0),

        .classifier_positive(classifier_positive),
        .ssi_scaled(ssi_scaled),

        .threshold_write(1'b0),
        .threshold_data(32'd0),

        .alarm(alarm),
        .alarm_led(alarm_led),
        .uart_tx_pin(uart_tx_pin),
        .uart_busy(uart_busy),

        .fsm_state(fsm_state),

        .dbg_persist(d_pers),
        .dbg_cross_valid(d_cv),
        .dbg_gate_pass(d_gate)
    );


    always #5 clk = ~clk;


    integer fd;
    integer alarm_fd;

    integer r;
    integer i;
    integer pred;
    integer ssi;

    integer alarms = 0;
    integer true_det = 0;
    integer false_det = 0;
    integer first_det = -1;

    reg alarm_d = 0;


    always @(posedge clk) begin
        alarm_d <= alarm;

        if (alarm && !alarm_d) begin

            alarms = alarms + 1;

            if (i >= 2995 && i <= 3035) begin

                true_det = true_det + 1;

                if (first_det < 0)
                    first_det = i;

                $display(
                    "ALARM at window %0d  -> INSIDE seizure (true detection)",
                    i
                );

                $fdisplay(
                    alarm_fd,
                    "ALARM at window %0d  -> INSIDE seizure (true detection)",
                    i
                );

                $fflush(alarm_fd);

            end else begin

                false_det = false_det + 1;

                $display(
                    "ALARM at window %0d  -> outside seizure (false alarm)",
                    i
                );

                $fdisplay(
                    alarm_fd,
                    "ALARM at window %0d  -> outside seizure (false alarm)",
                    i
                );

                $fflush(alarm_fd);

            end
        end
    end


    initial begin

        if ($value$plusargs("STREAM=%s", FILE)) ;
        if ($value$plusargs("ALARMLOG=%s", ALARM_FILE)) ;

        alarm_fd = $fopen(ALARM_FILE, "w");

        if (alarm_fd == 0) begin
            $display("ERROR: cannot create alarm_live.txt");
            $finish;
        end

        $display("Live alarm log opened: %0s", ALARM_FILE);

        fd = $fopen(FILE, "r");

        if (fd == 0) begin
            $display("ERROR: cannot open stream file: %0s", FILE);
            $fclose(alarm_fd);
            $finish;
        end

        repeat (4) @(negedge clk);

        rst_n = 1;

        repeat (2) @(negedge clk);

        for (i = 0; i < NUM_WINDOWS; i = i + 1) begin

            r = $fscanf(fd, "%d %d\n", pred, ssi);

            if (r != 2) begin
                $display(
                    "ERROR: stream read failed at window %0d",
                    i
                );
                $fclose(fd);
                $fclose(alarm_fd);
                $finish;
            end

            @(negedge clk);

            classifier_positive = pred[0];
            ssi_scaled = ssi;
            window_valid = 1;

            @(negedge clk);

            window_valid = 0;

            repeat (WIN_CLKS - 2) @(negedge clk);

        end

        repeat (4000) @(negedge clk);

        $fclose(fd);

        $display("");
        $display(
            "DONE: %0d alarm events (%0d inside seizure, %0d false)",
            alarms, true_det, false_det
        );

        if (first_det >= 0) begin

            $display(
                "SEIZURE DETECTED: first alarm at window %0d, latency = %0d s after 2996 s onset",
                first_det,
                first_det + 2 - 2996
            );

        end else begin

            $display("SEIZURE NOT DETECTED");

        end

        $fclose(alarm_fd);

        $display("Live alarm log closed.");

        $finish;

    end

endmodule
