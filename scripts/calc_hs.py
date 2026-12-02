import sys
import math

if len(sys.argv) < 2:
    print("Usage: py calc_hs.py <Hmin>")
    sys.exit(1)

hmin = float(sys.argv[1])
p_max = 2 ** (-hmin)

# For an 8-bit source (256 states), the minimal Shannon entropy occurs when
# the remaining probability is evenly distributed among the other 255 states.
p_other = (1.0 - p_max) / 255.0

if p_other <= 0:
    hs = 0.0
else:
    hs = - (p_max * math.log2(p_max)) - 255 * (p_other * math.log2(p_other))

print(f"Hmin: {hmin:.6f}")
print(f"P_max: {p_max:.6f}")
print(f"HS:   {hs:.6f}")
