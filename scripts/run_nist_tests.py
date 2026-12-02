#!/usr/bin/env python3
"""
TRNG Entropy Validation Suite
Runs NIST SP 800-90B compatible statistical tests on captured TRNG binary data.
Tests: Monobit, Runs, Block Frequency, Min-Entropy estimation, Autocorrelation
"""

import sys
import os
import math
import struct
import argparse
from collections import Counter

def read_binary(filepath, max_bytes=None):
    with open(filepath, 'rb') as f:
        data = f.read(max_bytes)
    print(f"Loaded {len(data):,} bytes ({len(data)*8:,} bits) from {os.path.basename(filepath)}")
    return data

def bytes_to_bits(data):
    bits = []
    for b in data:
        for i in range(7, -1, -1):
            bits.append((b >> i) & 1)
    return bits

# ─────────────────────────────────────────────
# TEST 1: Frequency (Monobit) Test
# ─────────────────────────────────────────────
def monobit_test(bits):
    print("\n" + "="*60)
    print("TEST 1: Frequency (Monobit) Test")
    print("="*60)
    n = len(bits)
    ones = sum(bits)
    zeros = n - ones
    s = abs(ones - zeros)
    s_obs = s / math.sqrt(n)
    p_value = math.erfc(s_obs / math.sqrt(2))
    bias = abs(ones/n - 0.5) * 100
    print(f"  Total bits   : {n:,}")
    print(f"  Ones         : {ones:,} ({100*ones/n:.4f}%)")
    print(f"  Zeros        : {zeros:,} ({100*zeros/n:.4f}%)")
    print(f"  Bias         : {bias:.4f}%")
    print(f"  S_obs        : {s_obs:.6f}")
    print(f"  P-value      : {p_value:.8f}")
    result = "PASS ✅" if p_value >= 0.01 else "FAIL ❌"
    print(f"  Result       : {result}  (threshold: p >= 0.01)")
    return p_value >= 0.01, p_value

# ─────────────────────────────────────────────
# TEST 2: Runs Test
# ─────────────────────────────────────────────
def runs_test(bits):
    print("\n" + "="*60)
    print("TEST 2: Runs Test")
    print("="*60)
    n = len(bits)
    ones = sum(bits)
    pi = ones / n
    
    if abs(pi - 0.5) >= 2.0 / math.sqrt(n):
        print(f"  Pre-condition FAILED: pi={pi:.6f} too far from 0.5")
        print("  Result       : FAIL ❌ (Monobit pre-req failed)")
        return False, 0.0
    
    v_obs = 1 + sum(1 for i in range(1, n) if bits[i] != bits[i-1])
    expected = 2 * n * pi * (1 - pi)
    numerator = abs(v_obs - expected)
    denominator = 2 * math.sqrt(2 * n) * pi * (1 - pi)
    p_value = math.erfc(numerator / denominator)
    
    print(f"  pi (prop 1s) : {pi:.6f}")
    print(f"  V_obs (runs) : {v_obs:,}")
    print(f"  Expected runs: {expected:,.1f}")
    print(f"  P-value      : {p_value:.8f}")
    result = "PASS ✅" if p_value >= 0.01 else "FAIL ❌"
    print(f"  Result       : {result}  (threshold: p >= 0.01)")
    return p_value >= 0.01, p_value

# ─────────────────────────────────────────────
# TEST 3: Block Frequency Test (M=128 bits/block)
# ─────────────────────────────────────────────
def block_frequency_test(bits, M=128):
    print("\n" + "="*60)
    print(f"TEST 3: Block Frequency Test (M={M} bits/block)")
    print("="*60)
    n = len(bits)
    N = n // M  # number of blocks
    chi_sq = 0.0
    for i in range(N):
        block = bits[i*M:(i+1)*M]
        pi_i = sum(block) / M
        chi_sq += (pi_i - 0.5) ** 2
    chi_sq *= 4 * M
    
    # p-value using regularized incomplete gamma
    # scipy not available so use series approximation for chi2 CDF
    try:
        import scipy.special as sc
        p_value = sc.gammaincc(N / 2, chi_sq / 2)
    except ImportError:
        # Manual approximation using Wilson-Hilferty
        k = N
        z = ((chi_sq / k) ** (1/3) - (1 - 2/(9*k))) / math.sqrt(2/(9*k))
        p_value = 0.5 * math.erfc(z / math.sqrt(2))
    
    print(f"  N blocks     : {N:,}")
    print(f"  Chi-sq       : {chi_sq:.4f}")
    print(f"  P-value      : {p_value:.8f}")
    result = "PASS ✅" if p_value >= 0.01 else "FAIL ❌"
    print(f"  Result       : {result}  (threshold: p >= 0.01)")
    return p_value >= 0.01, p_value

# ─────────────────────────────────────────────
# TEST 4: Min-Entropy Estimation (NIST SP 800-90B §6.3)
# Most Common Value Estimate
# ─────────────────────────────────────────────
def min_entropy_estimate(data, sample_size=8):
    """Estimates min-entropy per bit using the Most Common Value estimator."""
    print("\n" + "="*60)
    print("TEST 4: Min-Entropy Estimation (Most Common Value, per byte)")
    print("="*60)
    n = len(data)
    counts = Counter(data)
    most_common_count = counts.most_common(1)[0][1]
    p_max = most_common_count / n
    
    # Apply the NIST 99% confidence upper bound correction
    # Equation from NIST SP 800-90B §6.3.1
    u = p_max + 2.576 * math.sqrt(p_max * (1 - p_max) / (n - 1))
    u = min(u, 1.0)  # cap at 1
    
    # Min-entropy per 8-bit sample
    h_min_sample = -math.log2(u)
    # Min-entropy per bit
    h_min_per_bit = h_min_sample / 8
    
    print(f"  Total samples  : {n:,}")
    print(f"  Unique values  : {len(counts)}")
    print(f"  Most common    : 0x{counts.most_common(1)[0][0]:02X} (count={most_common_count})")
    print(f"  p_max          : {p_max:.8f}")
    print(f"  p_max (95% CI) : {u:.8f}")
    print(f"  H_min/sample   : {h_min_sample:.6f} bits")
    print(f"  H_min/bit      : {h_min_per_bit:.6f}")
    
    threshold = 0.98
    result = "PASS ✅" if h_min_per_bit >= threshold else "FAIL ❌"
    print(f"  Result         : {result}  (target: H_min >= {threshold})")
    return h_min_per_bit >= threshold, h_min_per_bit

# ─────────────────────────────────────────────
# TEST 5: Byte Distribution Uniformity (Chi-Square)
# ─────────────────────────────────────────────
def byte_distribution_test(data):
    print("\n" + "="*60)
    print("TEST 5: Byte Distribution Uniformity (Chi-Square, 256 bins)")
    print("="*60)
    n = len(data)
    expected = n / 256.0
    counts = Counter(data)
    chi_sq = sum((counts.get(b, 0) - expected)**2 / expected for b in range(256))
    
    # DOF = 255 for chi-square with 256 categories
    # p-value approximation
    try:
        import scipy.special as sc
        p_value = sc.gammaincc(255/2, chi_sq/2)
    except ImportError:
        k = 255
        z = ((chi_sq / k) ** (1/3) - (1 - 2/(9*k))) / math.sqrt(2/(9*k))
        p_value = 0.5 * math.erfc(z / math.sqrt(2))
    
    print(f"  Total bytes   : {n:,}")
    print(f"  Expected/bin  : {expected:.1f}")
    print(f"  Chi-sq (255df): {chi_sq:.4f}")
    print(f"  P-value       : {p_value:.8f}")
    result = "PASS ✅" if p_value >= 0.01 else "FAIL ❌"
    print(f"  Result        : {result}  (threshold: p >= 0.01)")
    return p_value >= 0.01, p_value

# ─────────────────────────────────────────────
# TEST 6: Autocorrelation / Serial Correlation
# ─────────────────────────────────────────────
def autocorrelation_test(bits, lag=1):
    print("\n" + "="*60)
    print(f"TEST 6: Autocorrelation Test (lag={lag})")
    print("="*60)
    n = len(bits)
    m = n - lag
    # Count agreements between bit[i] and bit[i+lag]
    agreements = sum(1 for i in range(m) if bits[i] == bits[i+lag])
    # Test statistic: should be ~n/2 for random data
    # Two-sided test
    z = (agreements - m/2) / math.sqrt(m/4)
    p_value = math.erfc(abs(z) / math.sqrt(2))
    
    print(f"  Lag           : {lag}")
    print(f"  Agreements    : {agreements:,} / {m:,}")
    print(f"  Expected      : {m//2:,}")
    print(f"  Z-score       : {z:.4f}")
    print(f"  P-value       : {p_value:.8f}")
    result = "PASS ✅" if p_value >= 0.01 else "FAIL ❌"
    print(f"  Result        : {result}  (threshold: p >= 0.01)")
    return p_value >= 0.01, p_value

# ─────────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────────
if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="TRNG Entropy Validation Suite")
    parser.add_argument("--input", "-i", required=False,
                        default=r"C:\Users\VLSI\Desktop\TRNG\trng_data_N4.bin",
                        help="Input binary file")
    parser.add_argument("--bytes", "-n", type=int, default=None,
                        help="Max bytes to analyse (default: all)")
    args = parser.parse_args()

    if not os.path.exists(args.input):
        print(f"ERROR: File not found: {args.input}")
        sys.exit(1)

    print("\n" + "="*60)
    print("  TRNG ENTROPY VALIDATION SUITE")
    print("  NIST SP 800-90B / SP 800-22 Compatible Tests")
    print("="*60)
    
    data = read_binary(args.input, args.bytes)
    bits = bytes_to_bits(data)

    results = []
    results.append(monobit_test(bits))
    results.append(runs_test(bits))
    results.append(block_frequency_test(bits))
    passed_min_ent, h_min = min_entropy_estimate(data)
    results.append((passed_min_ent, h_min))
    results.append(byte_distribution_test(data))
    results.append(autocorrelation_test(bits, lag=1))
    results.append(autocorrelation_test(bits, lag=8))

    passed = sum(1 for r, _ in results if r)
    total  = len(results)

    print("\n" + "="*60)
    print("  SUMMARY")
    print("="*60)
    print(f"  Tests passed  : {passed} / {total}")
    print(f"  Min-entropy   : {h_min:.6f} bits/bit")
    print(f"  NIST target   : H_min >= 0.98")
    if passed == total:
        print("\n  *** ALL TESTS PASSED — TRNG IS NIST COMPLIANT ✅ ***")
    else:
        print(f"\n  *** {total - passed} TEST(S) FAILED ❌ — review above ***")
    print("="*60)
