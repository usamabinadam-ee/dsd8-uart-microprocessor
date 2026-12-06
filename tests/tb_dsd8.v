`timescale 1ns/1ps
module tb_dsd8;
    reg clk = 1'b0;
    reg reset = 1'b1;
    wire [7:0] io_port;
    wire [7:0] io_wdata;
    wire io_rd;
    wire io_wr;
    wire halted;
    wire retire_valid;
    wire [8:0] retire_pc;
    wire [15:0] retire_ir;
    wire retire_rf_we;
    wire [2:0] retire_rf_addr;
    wire [7:0] retire_rf_data;
    wire retire_mem_we;
    wire [7:0] retire_mem_addr;
    wire [7:0] retire_mem_data;
    wire [3:0] retire_flags;
    integer retired = 0;

    always #5 clk = ~clk;

    dsd8_cpu #(.IMEM_FILE("tests/program.hex")) dut (
        .clk(clk), .reset(reset), .io_port(io_port), .io_wdata(io_wdata),
        .io_rdata(8'h00), .io_rd(io_rd), .io_wr(io_wr), .io_ready(1'b1),
        .halted(halted), .retire_valid(retire_valid), .retire_pc(retire_pc),
        .retire_ir(retire_ir), .retire_rf_we(retire_rf_we),
        .retire_rf_addr(retire_rf_addr), .retire_rf_data(retire_rf_data),
        .retire_mem_we(retire_mem_we), .retire_mem_addr(retire_mem_addr),
        .retire_mem_data(retire_mem_data), .retire_flags(retire_flags)
    );

    always @(posedge clk) begin
        if (retire_valid) begin
            retired = retired + 1;
            $display("%04d %03x %04x %01d %01d %02x %01d %02x %02x %01d%01d%01d%01d",
                     retired, retire_pc, retire_ir, retire_rf_we,
                     retire_rf_addr, retire_rf_data, retire_mem_we,
                     retire_mem_addr, retire_mem_data, retire_flags[3],
                     retire_flags[2], retire_flags[1], retire_flags[0]);
            case (retired)
                1: if (!retire_rf_we || retire_rf_addr != 3'd1 ||
                      retire_rf_data != 8'h0D) $fatal(1, "LDI R1 failed");
                2: if (!retire_rf_we || retire_rf_addr != 3'd2 ||
                      retire_rf_data != 8'h07) $fatal(1, "LDI R2 failed");
                3: if (!retire_rf_we || retire_rf_addr != 3'd3 ||
                      retire_rf_data != 8'h0A || retire_flags != 4'b0000)
                      $fatal(1, "XOR or flags failed");
                4: if (retire_rf_we || !halted) $fatal(1, "HLT failed");
                default: $fatal(1, "unexpected retirement");
            endcase
        end
        if (retired > 4)
            $fatal(1, "CPU did not halt");
    end

    initial begin
        repeat (2) @(negedge clk);
        reset = 1'b0;
        wait (halted);
        @(posedge clk);
        #1;
        if (retired != 4)
            $fatal(1, "expected four retired instructions, got %0d", retired);
        $display("PASS: DSD-8 smoke test");
        $finish;
    end
endmodule
