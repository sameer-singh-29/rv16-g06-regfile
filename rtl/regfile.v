`default_nettype none
`include "rv16_defs.vh"

module regfile #(parameter IMPL ="FF")
(
    input wire clk, rst,
    input wire [3:0] ra1,
    output reg [15:0] rd1,
    input wire [3:0] ra2,
    output reg [15:0] rd2,
    input wire we,
    input wire [3:0] wa,
    input wire [15:0] wd,
    input wire [3:0] dbg_addr,
    output wire [15:0] dbg_data
);

wire [15:0]r1_raw,r2_raw,dbg_raw;

localparam USE_LUTRAM =(IMPL=="LUTRAM");

generate
    if(USE_LUTRAM)
    begin : g_lutram
        (* ram_style = "distributed" *) reg[15:0]mem1[0:15];
        (* ram_style = "distributed" *) reg[15:0]mem2[0:15];
        (* ram_style = "distributed" *) reg[15:0]mem_dbg[0:15];

        always @(posedge clk) begin
            if (!rst&&we&&(wa!=4'd0))
            begin
                mem1[wa]<=wd;
                mem2[wa]<=wd;
                mem_dbg[wa]<=wd;
            end
        end
        
        

        assign r1_raw=mem1[ra1];
        assign r2_raw=mem2[ra2];
        assign dbg_raw=mem_dbg[dbg_addr];
    end else
    begin : g_ff
        reg [15:0]r[0:15];
        integer i;

        always @(posedge clk) 
        begin
            if(rst)
            begin
                for(i=0;i< 16;i= i+1)
                    r[i]<=16'd0;
            end else if(we&&(wa!= 4'd0))
            begin
                r[wa]<=wd;
            end
        end

        assign r1_raw =r[ra1];
        assign r2_raw =r[ra2];
        assign dbg_raw = r[dbg_addr];
    end
endgenerate



always @* begin
    rd1 =r1_raw;
    rd2 =r2_raw;
    if (ra1 ==4'd0)
        rd1 = 16'd0;
    else if (we&& (wa==ra1))
        rd1 =wd;

    if (ra2==4'd0)
        rd2 = 16'd0;
    else if (we&&(wa==ra2))
        rd2 =wd;
end

assign dbg_data=(dbg_addr==4'd0)?16'd0:dbg_raw;

endmodule
`default_nettype wire
