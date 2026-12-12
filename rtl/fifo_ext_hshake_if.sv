interface fifo_ext_hshake_if #(
    parameter int unsigned DWIDTH = 8, AWIDTH = 4
)(
    input logic clk
);
    timeunit 1ns / 1ps;

    logic rst_n, w_en, r_en;
    logic full, empty;

    logic [DWIDTH-1:0] d_in, d_out;

    //              Regions:
    //          N-1     0. prev step
    //          (in the setup time region of previous cycle)
    //
    //                  1. Preponed <--.
    //                  2. Active      |    =
    //                  3. NBA         |    simulator can
    //                  4. Reacitve  ---    cycle back into the previous regions
    //                  ......
    //                  N. Postponed

    clocking cb @(posedge clk);
        // #0step
        output d_in;
        output r_en;
        output w_en;

        // #1step
        input d_out;
        input full;
        input empty;
    endclocking: cb

    modport DUT (
        input clk,
        //  from TB
        input w_en, r_en, rst_n,
        input d_in,

        //  into TB
        output d_out,
        output full, empty
    );

    modport TEST (
       clocking cb,
       input  clk,
       output rst_n
    );

endinterface: fifo_ext_hshake_if
