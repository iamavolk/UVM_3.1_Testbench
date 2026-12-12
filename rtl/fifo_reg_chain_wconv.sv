// Copyright 2023 Barcelona Supercomputing Center (BSC)
// Copyright 2026 Alex Volkov
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Licensed under the Solderpad Hardware License v 2.1 (the “License”);
// you may not use this file except in compliance with the License, or,
// at your option, the Apache License version 2.0.
// You may obtain a copy of the License at
//
// https://solderpad.org/licenses/SHL-2.1/
//
// Unless required by applicable law or agreed to in writing, any work
// distributed under the License is distributed on an “AS IS” BASIS, WITHOUT
// WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
// License for the specific language governing permissions and limitations
// under the License.
//
// Original author:
// Jordi Fornt <jfornt@bsc.es>
//
// Modified by:
// Alex Volkov <avolk@berkeley.edu>

module fifo_reg_chain_wconv #(
    parameter int FIFO_POSITIONS = 8,
    parameter int IN_W           = 128,
    parameter int OUT_W          = 16
)(
    input  logic                 i_clk,
    input  logic                 i_rstn,

    input  logic [IN_W-1:0]      i_din,

    input  logic                 i_push,
    input  logic                 i_pop,
    input  logic                 i_clearfifo,

    output logic                 o_full,
    output logic                 o_empty,

    output logic [OUT_W-1:0]     o_dout
);

    localparam int N_ELEMENTS     = IN_W / OUT_W;
    localparam int N_ELM_BITS     = $clog2( N_ELEMENTS       );
    localparam int MEM_ADDR_WIDTH = $clog2( FIFO_POSITIONS+1 );

    localparam logic [N_ELM_BITS-1:0] LAST_ELEM = N_ELEMENTS-1;

    // pointers
    logic [MEM_ADDR_WIDTH-1:0]              ptr_d, ptr_q;
    logic     [N_ELM_BITS-1:0]              out_word_offset;

    logic                                   down_flag;

    // flags
    logic                                   empty, full;

    // reg chain
    logic [0:FIFO_POSITIONS-1][IN_W-1:0]    data_d_muxed, data_q;
    logic [0:FIFO_POSITIONS-1]              reg_en;
    logic [0:FIFO_POSITIONS-1]              mux_sel; // one-hot, TODO: assess design choice

    // out buffer
    logic [OUT_W-1:0]                       outbuf_d, outbuf_q;


    // ------------------------------------------------------------
    // Reg Chain
    // ------------------------------------------------------------
    always_comb begin: data_selection
        foreach (data_d_muxed[i])
            if (mux_sel[i])
                data_d_muxed[i] = i_din;
            else if (i == 0)
                data_d_muxed[i] = 0;
            else
                data_d_muxed[i] = data_q[i - 1];
    end: data_selection

    always_ff @(posedge i_clk, negedge i_rstn) begin: register_chain
        if (!i_rstn)
            data_q <= '0;
        else if (i_clearfifo)   // separated due to clearer intent: async reset vs sync clearfifo
            data_q <= '0;
        else foreach (data_q[i])
            if (reg_en[i])
                data_q[i] <= data_d_muxed[i];
    end: register_chain
    // ------------------------------------------------------------


    // -------------------------------------
    //  Output word offset index
    // -------------------------------------
    // Register/counter
    always_ff @(posedge i_clk, negedge i_rstn) begin: output_word_idx
        if(!i_rstn)
            out_word_offset <= 0;
        else if (i_clearfifo)
            out_word_offset <= 0; // same concern as line 84
        else if (i_pop && !empty)
            // Reset when overflow, otherwise count up
            out_word_offset <= ( out_word_offset == LAST_ELEM ) ? 0 : out_word_offset + 1;
    end: output_word_idx

    assign down_flag = ( out_word_offset == LAST_ELEM ) && ( i_pop ) && ( !empty );
    // ------------------------------------------------------------



    // --------------------------------------------------------
    //  Pointer counter - Up/Down Counter
    // --------------------------------------------------------
    always_comb begin: pointer_counter_next
        if (i_clearfifo)
            ptr_d = 0;

        else begin
            ptr_d = ptr_q;

            if (i_push && !down_flag && !full)
                ptr_d = ptr_q + 1;
            if (!i_push && down_flag)           //  down_flag -> non-empty fifo
                ptr_d = ptr_q - 1;
        end
    end: pointer_counter_next

    always_ff @(posedge i_clk, negedge i_rstn) begin: pointer_counter_state
        if (!i_rstn) ptr_q <= 0;
        else         ptr_q <= ptr_d;
    end: pointer_counter_state
    // --------------------------------------------------------



    // ------------------------------------------------------------
    //  Register Chain control
    //
    //  This section is arguably the most critical of the enitre design
    //  hence the level of verbosity.
    // ------------------------------------------------------------
    always_comb begin: reg_chain_ctrl_mux
        mux_sel = 0;

        foreach (mux_sel[i])
            // slang lint_off sign-conversion
            if ( ptr_q == ( FIFO_POSITIONS-1-i ) && i_push )
            begin: push_into_pointed_at_reg

                if ( down_flag && ( i < FIFO_POSITIONS-1 ) )
                begin: last_subword_to_pushout
                    mux_sel[i + 1] = 1;
                end: last_subword_to_pushout

                else begin: not_the_last_one
                    mux_sel[i] = 1;
                end: not_the_last_one

            end: push_into_pointed_at_reg

    end: reg_chain_ctrl_mux

    always_comb begin: reg_chain_ctrl_en
        if (down_flag)
            reg_en = '1;
        else foreach (mux_sel[i])
            reg_en[i] = ( mux_sel[i] && !full );
    end: reg_chain_ctrl_en
    // ------------------------------------------------------------



    // ------------------------
    //  Full & Empty flags
    // ------------------------
    //  internal signals
    assign full    = ( ptr_q == FIFO_POSITIONS );
    assign empty   = ( ptr_q == 0              );

    //  external/interface
    assign o_full  = full;
    assign o_empty = empty;
    // --------------------------------------------------------



    // ------------------------
    //  Output Data management
    // ------------------------
    always_comb begin: output_mux
        outbuf_d = 0;
        for (int i = 0; i < N_ELEMENTS; ++i)
            if ( i == out_word_offset )
                outbuf_d = data_q[FIFO_POSITIONS-1][i*OUT_W+:OUT_W];
    end: output_mux

    always_ff @(posedge i_clk, negedge i_rstn) begin: output_reg
        if(~i_rstn)
            outbuf_q <= '0;
        else if (i_clearfifo)
            outbuf_q <= 0;
        else if (i_pop)      // i_pop acts as read enable
            outbuf_q <= outbuf_d;
    end: output_reg

    assign o_dout = outbuf_q;

endmodule: fifo_reg_chain_wconv
