`timescale 1ns / 1ps

module sha256_core (
    input  wire         clk_i,
    input  wire         rst_n_i,
    input  wire         init_i,
    input  wire         next_i,
    input  wire [511:0] block_i,
    output wire [255:0] digest_o,
    output wire         ready_o
);

    localparam [31:0] H0 = 32'h6a09e667, H1 = 32'hbb67ae85, H2 = 32'h3c6ef372, H3 = 32'ha54ff53a,
                      H4 = 32'h510e527f, H5 = 32'h9b05688c, H6 = 32'h1f83d9ab, H7 = 32'h5be0cd19;

    reg [31:0] h [0:7];
    reg [31:0] a, b, c, d, e, f, g, hh;
    reg [31:0] w [0:15];
    reg [5:0]  t;
    reg [1:0]  state;

    assign ready_o = (state == 0);
    assign digest_o = {h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7]};

    function [31:0] rotr; input [31:0] x; input [4:0] n; rotr = (x >> n) | (x << (32 - n)); endfunction
    function [31:0] maj; input [31:0] x, y, z; maj = (x & y) ^ (x & z) ^ (y & z); endfunction
    function [31:0] ch;  input [31:0] x, y, z; ch  = (x & y) ^ ((~x) & z); endfunction
    function [31:0] sig0; input [31:0] x; sig0 = rotr(x, 2) ^ rotr(x, 13) ^ rotr(x, 22); endfunction
    function [31:0] sig1; input [31:0] x; sig1 = rotr(x, 6) ^ rotr(x, 11) ^ rotr(x, 25); endfunction
    function [31:0] s0;   input [31:0] x; s0   = rotr(x, 7) ^ rotr(x, 18) ^ (x >> 3); endfunction
    function [31:0] s1;   input [31:0] x; s1   = rotr(x, 17) ^ rotr(x, 19) ^ (x >> 10); endfunction

    reg [31:0] k_val;
    always @(*) begin
        case (t)
            0: k_val = 32'h428a2f98; 1: k_val = 32'h71374491; 2: k_val = 32'hb5c0fbcf; 3: k_val = 32'he9b5dba5;
            4: k_val = 32'h3956c25b; 5: k_val = 32'h59f111f1; 6: k_val = 32'h923f82a4; 7: k_val = 32'hab1c5ed5;
            8: k_val = 32'hd807aa98; 9: k_val = 32'h12835b01; 10: k_val = 32'h243185be; 11: k_val = 32'h550c7dc3;
            12: k_val = 32'h72be5d74; 13: k_val = 32'h80deb1fe; 14: k_val = 32'h9bdc06a7; 15: k_val = 32'hc19bf174;
            16: k_val = 32'he49b69c1; 17: k_val = 32'hefbe4786; 18: k_val = 32'h0fc19dc6; 19: k_val = 32'h240ca1cc;
            20: k_val = 32'h2de92c6f; 21: k_val = 32'h4a7484aa; 22: k_val = 32'h5cb0a9dc; 23: k_val = 32'h76f988da;
            24: k_val = 32'h983e5152; 25: k_val = 32'ha831c66d; 26: k_val = 32'hb00327c8; 27: k_val = 32'hbf597fc7;
            28: k_val = 32'hc6e00bf3; 29: k_val = 32'hd5a79147; 30: k_val = 32'h06ca6351; 31: k_val = 32'h14292967;
            32: k_val = 32'h27b70a85; 33: k_val = 32'h2e1b2138; 34: k_val = 32'h4d2c6dfc; 35: k_val = 32'h53380d13;
            36: k_val = 32'h650a7354; 37: k_val = 32'h766a0abb; 38: k_val = 32'h81c2c92e; 39: k_val = 32'h92722c85;
            40: k_val = 32'ha2bfe8a1; 41: k_val = 32'ha81a664b; 42: k_val = 32'hc24b8b70; 43: k_val = 32'hc76c51a3;
            44: k_val = 32'hd192e819; 45: k_val = 32'hd6990624; 46: k_val = 32'hf40e3585; 47: k_val = 32'h106aa070;
            48: k_val = 32'h19a4c116; 49: k_val = 32'h1e376c08; 50: k_val = 32'h2748774c; 51: k_val = 32'h34b0bcb5;
            52: k_val = 32'h391c0cb3; 53: k_val = 32'h4ed8aa4a; 54: k_val = 32'h5b9cca4f; 55: k_val = 32'h682e6ff3;
            56: k_val = 32'h748f82ee; 57: k_val = 32'h78a5636f; 58: k_val = 32'h84c87814; 59: k_val = 32'h8cc70208;
            60: k_val = 32'h90befffa; 61: k_val = 32'ha4506ceb; 62: k_val = 32'hbef9a3f7; 63: k_val = 32'hc67178f2;
            default: k_val = 0;
        endcase
    end

    // Module-scope procedural variables (Verilog-2001 compatible)
    reg [31:0] t1_r, t2_r, w_next_r;

    always @(posedge clk_i) begin
        if (!rst_n_i) begin
            state <= 2'd0;
            h[0] <= H0; h[1] <= H1; h[2] <= H2; h[3] <= H3;
            h[4] <= H4; h[5] <= H5; h[6] <= H6; h[7] <= H7;
        end else begin
            case (state)
                // IDLE
                2'd0: begin
                    if (init_i) begin
                        h[0] <= H0; h[1] <= H1; h[2] <= H2; h[3] <= H3;
                        h[4] <= H4; h[5] <= H5; h[6] <= H6; h[7] <= H7;
                    end
                    if (next_i) begin
                        w[0]  <= block_i[511:480]; w[1]  <= block_i[479:448];
                        w[2]  <= block_i[447:416]; w[3]  <= block_i[415:384];
                        w[4]  <= block_i[383:352]; w[5]  <= block_i[351:320];
                        w[6]  <= block_i[319:288]; w[7]  <= block_i[287:256];
                        w[8]  <= block_i[255:224]; w[9]  <= block_i[223:192];
                        w[10] <= block_i[191:160]; w[11] <= block_i[159:128];
                        w[12] <= block_i[127:96];  w[13] <= block_i[95:64];
                        w[14] <= block_i[63:32];   w[15] <= block_i[31:0];
                        a <= h[0]; b <= h[1]; c <= h[2]; d  <= h[3];
                        e <= h[4]; f <= h[5]; g <= h[6]; hh <= h[7];
                        t     <= 6'd0;
                        state <= 2'd1;
                    end
                end
                // ROUND (single-cycle per round, correct W schedule)
                2'd1: begin
                    // Message schedule expansion
                    if (t < 6'd16)
                        w_next_r = w[t[3:0]];
                    else
                        w_next_r = s1(w[(t-6'd2)  & 4'hF])
                                 + w[(t-6'd7)  & 4'hF]
                                 + s0(w[(t-6'd15) & 4'hF])
                                 + w[(t-6'd16) & 4'hF];
                    // Write back expanded word (overwrites oldest slot)
                    w[t[3:0]] <= w_next_r;
                    // Round computation
                    t1_r = hh + sig1(e) + ch(e, f, g) + k_val + w_next_r;
                    t2_r = sig0(a) + maj(a, b, c);
                    // Rotate working variables
                    hh <= g;
                    g  <= f;
                    f  <= e;
                    e  <= d + t1_r;
                    d  <= c;
                    c  <= b;
                    b  <= a;
                    a  <= t1_r + t2_r;
                    if (t == 6'd63)
                        state <= 2'd2;
                    else
                        t <= t + 6'd1;
                end
                // DONE: add back to hash state
                2'd2: begin
                    h[0] <= h[0] + a; h[1] <= h[1] + b;
                    h[2] <= h[2] + c; h[3] <= h[3] + d;
                    h[4] <= h[4] + e; h[5] <= h[5] + f;
                    h[6] <= h[6] + g; h[7] <= h[7] + hh;
                    state <= 2'd0;
                end
                default: state <= 2'd0;
            endcase
        end
    end
endmodule
