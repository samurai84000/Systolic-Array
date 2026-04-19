// ============================================================================
// systolic_pe_new.sv
// ----------------------------------------------------------------------------
// Pipelined processing element for a systolic array.
//
// Behavior:
// - Latches A input and forwards it to the right neighbor one cycle later
// - Latches B input and forwards it to the lower neighbor one cycle later
// - Multiplies A*B in one pipeline stage
// - Accumulates the registered product into the partial sum in a second stage
//
// Notes:
// - This improves PE timing by separating the multiply and add paths
// - PE accumulation latency increases by one cycle versus the original PE
// ============================================================================

module systolic_pe_new
#(
    parameter DATA_W = 8,
    parameter ACC_W  = 32
)(
    input  logic                     clk,
    input  logic                     rst,
    input  logic                     clear_i,

    input  logic signed [DATA_W-1:0] a_in_i,
    input  logic                     a_valid_i,
    input  logic signed [DATA_W-1:0] b_in_i,
    input  logic                     b_valid_i,

    output logic signed [DATA_W-1:0] a_out_o,
    output logic                     a_valid_o,
    output logic signed [DATA_W-1:0] b_out_o,
    output logic                     b_valid_o,
    output logic signed [ACC_W-1:0]  psum_o
);

    logic signed [DATA_W-1:0] a_reg;
    logic signed [DATA_W-1:0] b_reg;
    logic                     a_valid_reg;
    logic                     b_valid_reg;
    logic signed [ACC_W-1:0]  product_reg;
    logic                     product_valid_reg;
    logic signed [ACC_W-1:0]  psum_reg;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            a_reg             <= '0;
            b_reg             <= '0;
            a_valid_reg       <= 1'b0;
            b_valid_reg       <= 1'b0;
            product_reg       <= '0;
            product_valid_reg <= 1'b0;
            psum_reg          <= '0;
        end
        else if (clear_i) begin
            a_reg             <= '0;
            b_reg             <= '0;
            a_valid_reg       <= 1'b0;
            b_valid_reg       <= 1'b0;
            product_reg       <= '0;
            product_valid_reg <= 1'b0;
            psum_reg          <= '0;
        end
        else begin
            a_reg       <= a_in_i;
            b_reg       <= b_in_i;
            a_valid_reg <= a_valid_i;
            b_valid_reg <= b_valid_i;

            product_valid_reg <= a_valid_i && b_valid_i;
            if (a_valid_i && b_valid_i) begin
                product_reg <= $signed(a_in_i) * $signed(b_in_i);
            end
            else begin
                product_reg <= '0;
            end

            if (product_valid_reg) begin
                psum_reg <= psum_reg + product_reg;
            end
        end
    end

    assign a_out_o   = a_reg;
    assign a_valid_o = a_valid_reg;
    assign b_out_o   = b_reg;
    assign b_valid_o = b_valid_reg;
    assign psum_o    = psum_reg;

endmodule
