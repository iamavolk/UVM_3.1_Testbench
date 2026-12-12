module clock_gen #(
    parameter int unsigned T = 10
)(
    output bit clk
);
    bit local_clk = 0;
    assign clk = local_clk;

    always #(T/2) local_clk = ~local_clk;
endmodule: clock_gen
