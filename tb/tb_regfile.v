`timescale 1ns/1ps
`default_nettype none
`include "rv16_defs.vh"

module tb_regfile;

reg clk;
reg rst;
reg [3:0] ra1, ra2, wa, dbg_addr;
reg we;
reg [15:0] wd;

wire [15:0] rd1_ff, rd2_ff, dbg_ff;
wire [15:0] rd1_lut, rd2_lut, dbg_lut;

regfile #(.IMPL("FF")) dut_ff (
    .clk(clk), .rst(rst),
    .ra1(ra1), .rd1(rd1_ff),
    .ra2(ra2), .rd2(rd2_ff),
    .we(we), .wa(wa), .wd(wd),
    .dbg_addr(dbg_addr), .dbg_data(dbg_ff)
);

regfile #(.IMPL("LUTRAM")) dut_lut (
    .clk(clk), .rst(rst),
    .ra1(ra1), .rd1(rd1_lut),
    .ra2(ra2), .rd2(rd2_lut),
    .we(we), .wa(wa), .wd(wd),
    .dbg_addr(dbg_addr), .dbg_data(dbg_lut)
);

initial clk = 1'b0;
always #10 clk = ~clk;

reg [15:0] ref_ff [0:15];
reg [15:0] ref_lut [0:15];
reg [15:0] lut_written;

integer errors, lut_errors;
integer i, p, c, seed;
reg [15:0] pat;
reg check_lut;

function [15:0] expected_rd;
    input [3:0] a;
    input [15:0] stored;
    begin
        if (a == 4'd0)
            expected_rd = 16'd0;
        else if (we && (wa == a))
            expected_rd = wd;
        else
            expected_rd = stored;
    end
endfunction

task step_cycle;
    input t_rst;
    input t_we;
    input [3:0] t_wa;
    input [15:0] t_wd;
    input [3:0] t_ra1;
    input [3:0] t_ra2;
    input [3:0] t_dbg;
    reg [15:0] exp1, exp2, expd;
    integer k;
    begin
        rst = t_rst; we = t_we; wa = t_wa; wd = t_wd;
        ra1 = t_ra1; ra2 = t_ra2; dbg_addr = t_dbg;
        #4;

        exp1 = expected_rd(ra1, ref_ff[ra1]);
        exp2 = expected_rd(ra2, ref_ff[ra2]);
        expd = (dbg_addr == 4'd0) ? 16'd0 : ref_ff[dbg_addr];

        if (rd1_ff !== exp1) begin
            $display("ERR FF rd1 x%0d got=%h exp=%h t=%0t", ra1, rd1_ff, exp1, $time);
            errors = errors + 1;
        end
        if (rd2_ff !== exp2) begin
            $display("ERR FF rd2 x%0d got=%h exp=%h t=%0t", ra2, rd2_ff, exp2, $time);
            errors = errors + 1;
        end
        if (dbg_ff !== expd) begin
            $display("ERR FF dbg x%0d got=%h exp=%h t=%0t", dbg_addr, dbg_ff, expd, $time);
            errors = errors + 1;
        end

        if (check_lut) begin
            if ((ra1 == 4'd0) || (we && (wa == ra1)) || lut_written[ra1]) begin
                exp1 = expected_rd(ra1, ref_lut[ra1]);
                if (rd1_lut !== exp1) begin
                    $display("ERR LUT rd1 x%0d got=%h exp=%h t=%0t", ra1, rd1_lut, exp1, $time);
                    errors = errors + 1;
                    lut_errors = lut_errors + 1;
                end
            end
            if ((ra2 == 4'd0) || (we && (wa == ra2)) || lut_written[ra2]) begin
                exp2 = expected_rd(ra2, ref_lut[ra2]);
                if (rd2_lut !== exp2) begin
                    $display("ERR LUT rd2 x%0d got=%h exp=%h t=%0t", ra2, rd2_lut, exp2, $time);
                    errors = errors + 1;
                    lut_errors = lut_errors + 1;
                end
            end
            if ((dbg_addr == 4'd0) || lut_written[dbg_addr]) begin
                expd = (dbg_addr == 4'd0) ? 16'd0 : ref_lut[dbg_addr];
                if (dbg_lut !== expd) begin
                    $display("ERR LUT dbg x%0d got=%h exp=%h t=%0t", dbg_addr, dbg_lut, expd, $time);
                    errors = errors + 1;
                    lut_errors = lut_errors + 1;
                end
            end
        end

        @(posedge clk);
        if (rst) begin
            for (k = 0; k < 16; k = k + 1)
                ref_ff[k] = 16'd0;
        end else if (we && (wa != 4'd0)) begin
            ref_ff[wa] = wd;
            ref_lut[wa] = wd;
            lut_written[wa] = 1'b1;
        end
        #1;
    end
endtask

initial begin
    $dumpfile("tb_regfile.vcd");
    $dumpvars(0, tb_regfile);

    errors = 0;
    lut_errors = 0;
    lut_written = 16'h0000;
    check_lut = 1'b0;
    seed = 32'h12345678;

    for (i = 0; i < 16; i = i + 1) begin
        ref_ff[i] = 16'd0;
        ref_lut[i] = 16'd0;
    end

    rst = 1'b1; we = 1'b0; wa = 4'd0; wd = 16'd0;
    ra1 = 4'd0; ra2 = 4'd0; dbg_addr = 4'd0;
    @(posedge clk); #1;
    step_cycle(1'b1, 1'b0, 4'd0, 16'd0, 4'd0, 4'd0, 4'd0);
    step_cycle(1'b1, 1'b0, 4'd0, 16'd0, 4'd0, 4'd0, 4'd0);

    // timing diagram (50 MHz, 20 ns period)
    $display("TD: timing diagram check");
    step_cycle(1'b0, 1'b0, 4'hx, 16'hxxxx, 4'd5, 4'd3, 4'd5);
    step_cycle(1'b0, 1'b1, 4'd5, 16'h1234, 4'd5, 4'd3, 4'd5);
    step_cycle(1'b0, 1'b0, 4'hx, 16'hxxxx, 4'd5, 4'd3, 4'd5);
    step_cycle(1'b0, 1'b1, 4'd0, 16'hFFFF, 4'd5, 4'd0, 4'd0);
    step_cycle(1'b0, 1'b0, 4'hx, 16'hxxxx, 4'd5, 4'd0, 4'd0);

    // T06-1
    $display("T06-1: reset test");
    for (i = 1; i < 16; i = i + 1)
        step_cycle(1'b0, 1'b1, i[3:0], 16'hA000 | i[15:0], 4'd0, 4'd0, 4'd0);
    step_cycle(1'b1, 1'b1, 4'd7, 16'hBEEF, 4'd7, 4'd7, 4'd7);
    for (i = 0; i < 16; i = i + 1)
        step_cycle(1'b0, 1'b0, 4'd0, 16'd0, i[3:0], i[3:0], i[3:0]);

    check_lut = 1'b1;

    // T06-2
    $display("T06-2: pattern test");
    for (p = 0; p < 34; p = p + 1) begin
        if (p < 16) pat = 16'h0001 << p;
        else if (p < 32) pat = ~(16'h0001 << (p - 16));
        else if (p == 32) pat = 16'hAAAA;
        else pat = 16'h5555;

        for (i = 0; i < 16; i = i + 1)
            step_cycle(1'b0, 1'b1, i[3:0], pat ^ {4{i[3:0]}}, i[3:0], 4'd0, i[3:0]);
        for (i = 0; i < 16; i = i + 1)
            step_cycle(1'b0, 1'b0, 4'd0, 16'd0, i[3:0], 4'd15 - i[3:0], i[3:0]);
    end

    // T06-3
    $display("T06-3: x0 write ignore");
    step_cycle(1'b0, 1'b1, 4'd0, 16'hFFFF, 4'd0, 4'd0, 4'd0);
    step_cycle(1'b0, 1'b1, 4'd0, 16'h1234, 4'd0, 4'd0, 4'd0);
    step_cycle(1'b0, 1'b0, 4'd0, 16'h0000, 4'd0, 4'd0, 4'd0);

    // T06-4
    $display("T06-4: bypass test");
    for (i = 1; i < 16; i = i + 1) begin
        step_cycle(1'b0, 1'b1, i[3:0], 16'hB100 | i[15:0], i[3:0], 4'd0, i[3:0]);
        step_cycle(1'b0, 1'b1, i[3:0], 16'hB200 | i[15:0], 4'd0, i[3:0], i[3:0]);
        step_cycle(1'b0, 1'b1, i[3:0], 16'hB300 | i[15:0], i[3:0], i[3:0], i[3:0]);
        step_cycle(1'b0, 1'b0, i[3:0], 16'hC0DE, i[3:0], i[3:0], i[3:0]);
    end

    // T06-5
    $display("T06-5: same reg and debug port");
    for (i = 0; i < 16; i = i + 1)
        step_cycle(1'b0, 1'b0, 4'd0, 16'd0, i[3:0], i[3:0], i[3:0]);
    step_cycle(1'b0, 1'b1, 4'd9, 16'h5A5A, 4'd9, 4'd9, 4'd9);
    step_cycle(1'b0, 1'b0, 4'd9, 16'h0000, 4'd9, 4'd9, 4'd9);

    // T06-6
    $display("T06-6: 10000 random cycles");
    for (c = 0; c < 10000; c = c + 1) begin
        step_cycle(
            (($random(seed) & 511) == 0),
            ($random(seed) & 1),
            $random(seed),
            $random(seed),
            $random(seed),
            $random(seed),
            $random(seed)
        );
    end

    // T06-7
    $display("T06-7: LUTRAM errors = %0d", lut_errors);

    if (errors == 0)
        $display("PASS");
    else
        $display("FAIL: %0d errors", errors);

    $finish;
end

endmodule
`default_nettype wire
