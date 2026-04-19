// ============================================================================
// systolic_array_core_new.sv
// ----------------------------------------------------------------------------
// Systolic-array compute core matched to the pipelined PE implementation.
//
// Current scope:
// - square array only
// - boundary-fed dataflow
// - hardcoded-cycle completion rule for NxN by NxN with pipelined PE:
//   total cycles = 3N - 1
// - result kept inside PE accumulators and exposed directly
//
// Compared to the original core, this version accounts for the extra
// multiply/accumulate pipeline stage inside each PE.
// ============================================================================

module systolic_array_core_new
#(
    parameter ARRAY_SIZE = 8,
    parameter DATA_W     = 8,
    parameter ACC_W      = 32
)(
    input  logic clk,
    input  logic rst,
    input  logic start_i,

    input  logic signed [ARRAY_SIZE*DATA_W-1:0] a_left_flat_i,
    input  logic        [ARRAY_SIZE-1:0]        a_left_valid_i,
    input  logic signed [ARRAY_SIZE*DATA_W-1:0] b_top_flat_i,
    input  logic        [ARRAY_SIZE-1:0]        b_top_valid_i,

    output logic busy_o,
    output logic done_o,
    output logic signed [ARRAY_SIZE*ARRAY_SIZE*ACC_W-1:0] result_flat_o
);

    localparam TOTAL_CYCLES = (3 * ARRAY_SIZE) - 1;
    localparam CYCLE_W      = (TOTAL_CYCLES > 1) ? $clog2(TOTAL_CYCLES) : 1;

    typedef enum logic [1:0] {
        IDLE_ST,
        RUN_ST,
        DONE_ST
    } state_t;

    state_t state_reg, state_next;
    logic [CYCLE_W-1:0] cycle_reg, cycle_next;
    logic               clear_pe_w;

    logic signed [DATA_W-1:0] a_bus       [0:ARRAY_SIZE-1][0:ARRAY_SIZE];
    logic                     a_valid_bus [0:ARRAY_SIZE-1][0:ARRAY_SIZE];
    logic signed [DATA_W-1:0] b_bus       [0:ARRAY_SIZE][0:ARRAY_SIZE-1];
    logic                     b_valid_bus [0:ARRAY_SIZE][0:ARRAY_SIZE-1];
    genvar row_idx, col_idx;

    generate
        for (row_idx = 0; row_idx < ARRAY_SIZE; row_idx++) begin : gen_a_boundary
            assign a_bus[row_idx][0]       = (state_reg == RUN_ST) ? a_left_flat_i[(row_idx * DATA_W) +: DATA_W] : '0;
            assign a_valid_bus[row_idx][0] = (state_reg == RUN_ST) ? a_left_valid_i[row_idx] : 1'b0;
        end

        for (col_idx = 0; col_idx < ARRAY_SIZE; col_idx++) begin : gen_b_boundary
            assign b_bus[0][col_idx]       = (state_reg == RUN_ST) ? b_top_flat_i[(col_idx * DATA_W) +: DATA_W] : '0;
            assign b_valid_bus[0][col_idx] = (state_reg == RUN_ST) ? b_top_valid_i[col_idx] : 1'b0;
        end

        for (row_idx = 0; row_idx < ARRAY_SIZE; row_idx++) begin : gen_rows
            for (col_idx = 0; col_idx < ARRAY_SIZE; col_idx++) begin : gen_cols
                systolic_pe_new #(
                    .DATA_W (DATA_W),
                    .ACC_W  (ACC_W)
                ) u_pe (
                    .clk       (clk),
                    .rst       (rst),
                    .clear_i   (clear_pe_w),
                    .a_in_i    (a_bus[row_idx][col_idx]),
                    .a_valid_i (a_valid_bus[row_idx][col_idx]),
                    .b_in_i    (b_bus[row_idx][col_idx]),
                    .b_valid_i (b_valid_bus[row_idx][col_idx]),
                    .a_out_o   (a_bus[row_idx][col_idx + 1]),
                    .a_valid_o (a_valid_bus[row_idx][col_idx + 1]),
                    .b_out_o   (b_bus[row_idx + 1][col_idx]),
                    .b_valid_o (b_valid_bus[row_idx + 1][col_idx]),
                    .psum_o    (result_flat_o[((row_idx * ARRAY_SIZE) + col_idx) * ACC_W +: ACC_W])
                );
            end
        end
    endgenerate

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state_reg <= IDLE_ST;
            cycle_reg <= '0;
        end
        else begin
            state_reg <= state_next;
            cycle_reg <= cycle_next;
        end
    end

    always_comb begin
        state_next = state_reg;
        cycle_next = cycle_reg;
        busy_o     = 1'b0;
        done_o     = 1'b0;
        clear_pe_w = 1'b0;

        case (state_reg)
            IDLE_ST: begin
                cycle_next = '0;
                if (start_i) begin
                    clear_pe_w = 1'b1;
                    state_next = RUN_ST;
                end
            end

            RUN_ST: begin
                busy_o = 1'b1;
                if (cycle_reg == CYCLE_W'(TOTAL_CYCLES - 1)) begin
                    state_next = DONE_ST;
                end
                else begin
                    cycle_next = cycle_reg + 1'b1;
                end
            end

            DONE_ST: begin
                done_o     = 1'b1;
                cycle_next = '0;

                if (start_i) begin
                    clear_pe_w = 1'b1;
                    state_next = RUN_ST;
                end
            end

            default: begin
                state_next = IDLE_ST;
                cycle_next = '0;
            end
        endcase
    end

endmodule
