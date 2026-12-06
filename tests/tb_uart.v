`timescale 1ns/1ps
module tb_uart;
    localparam integer CLKS_PER_BIT = 16;
    reg clk = 1'b0;
    reg reset = 1'b1;
    reg [7:0] bus_port = 8'h00;
    reg [7:0] bus_write_data = 8'h00;
    wire [7:0] bus_read_data;
    reg bus_read = 1'b0;
    reg bus_write = 1'b0;
    wire bus_ready;
    reg rx = 1'b1;
    wire tx;
    integer bit_number;
    reg [7:0] sent_byte = 8'hA6;
    reg [7:0] received_byte = 8'h3C;

    always #5 clk = ~clk;

    uart #(.CLOCK_HZ(1600), .BAUD_RATE(100)) dut (
        .clk(clk), .reset(reset), .bus_port(bus_port),
        .bus_write_data(bus_write_data), .bus_read_data(bus_read_data),
        .bus_read(bus_read), .bus_write(bus_write), .bus_ready(bus_ready),
        .rx(rx), .tx(tx)
    );

    task send_uart_byte;
        input [7:0] data;
        integer bit_index;
        begin
            @(negedge clk);
            rx = 1'b0;
            repeat (CLKS_PER_BIT) @(posedge clk);
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                @(negedge clk);
                rx = data[bit_index];
                repeat (CLKS_PER_BIT) @(posedge clk);
            end
            @(negedge clk);
            rx = 1'b1;
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    task receive_tx_byte;
        input [7:0] expected;
        integer bit_index;
        begin
            wait (tx == 1'b0);
            repeat (CLKS_PER_BIT / 2) @(posedge clk);
            if (tx !== 1'b0) $fatal(1, "TX start bit incorrect");
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                repeat (CLKS_PER_BIT) @(posedge clk);
                if (tx !== expected[bit_index])
                    $fatal(1, "TX bit %0d incorrect", bit_index);
            end
            repeat (CLKS_PER_BIT) @(posedge clk);
            if (tx !== 1'b1) $fatal(1, "TX stop bit incorrect");
        end
    endtask

    initial begin
        repeat (3) @(negedge clk);
        reset = 1'b0;

        bus_port = 8'hF1;
        bus_read = 1'b1;
        #1;
        if (!bus_ready || bus_read_data != 8'h01)
            $fatal(1, "initial UART status must report TX ready");
        bus_read = 1'b0;

        bus_port = 8'hF0;
        bus_read = 1'b1;
        #1;
        if (bus_ready) $fatal(1, "RX data read should wait for a byte");
        bus_read = 1'b0;

        send_uart_byte(received_byte);
        bus_port = 8'hF1;
        bus_read = 1'b1;
        #1;
        if (!bus_ready || bus_read_data != 8'h03)
            $fatal(1, "status must report TX ready and RX valid");
        bus_read = 1'b0;

        bus_port = 8'hF0;
        bus_read = 1'b1;
        #1;
        if (!bus_ready || bus_read_data != received_byte)
            $fatal(1, "received UART byte mismatch");
        @(posedge clk);
        #1;
        bus_read = 1'b0;
        bus_port = 8'hF1;
        #1;
        if (bus_read_data != 8'h01)
            $fatal(1, "reading data must clear RX valid");
        bus_read = 1'b1;
        #1;
        bus_read = 1'b0;

        bus_port = 8'hF0;
        bus_write_data = sent_byte;
        bus_write = 1'b1;
        #1;
        if (!bus_ready) $fatal(1, "TX should be ready for first byte");
        @(posedge clk);
        #1;
        bus_write = 1'b0;
        if (bus_ready) $fatal(1, "TX should be busy after accepting a byte");
        receive_tx_byte(sent_byte);

        wait (bus_ready === 1'b0);
        repeat (CLKS_PER_BIT) @(posedge clk);
        bus_port = 8'hF1;
        bus_read = 1'b1;
        #1;
        if (!bus_ready || bus_read_data != 8'h01)
            $fatal(1, "TX ready status did not return after transmission");

        $display("PASS: UART RX, TX, status, and ready handshake");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "UART test timed out");
    end
endmodule
