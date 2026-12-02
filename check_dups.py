import struct
with open('C:/Users/VLSI/Desktop/TRNG/trng_output_10Mbit.bin', 'rb') as f:
    data = f.read()
    
words = []
for i in range(0, len(data), 2):
    if i+1 < len(data):
        w = struct.unpack('<H', data[i:i+2])[0]
        words.append(w)

dups = 0
max_consecutive = 0
current_consecutive = 0
prev = None

for w in words:
    if w == prev:
        current_consecutive += 1
        dups += 1
        if current_consecutive > max_consecutive:
            max_consecutive = current_consecutive
    else:
        current_consecutive = 0
    prev = w

print('Total duplicate words: {}'.format(dups))
print('Max consecutive duplicate words: {}'.format(max_consecutive))
