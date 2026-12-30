"""Converts an 8-bit RGB PNG to RGBA in place (stdlib only). Usage: png_add_alpha.py FILE"""
import sys, zlib, struct
p = sys.argv[1]
d = open(p, 'rb').read()
pos = 8; idat = b''
while pos < len(d):
    n, t = struct.unpack('>I4s', d[pos:pos+8]); c = d[pos+8:pos+8+n]; pos += 12+n
    if t == b'IHDR': w, h, bd, ct = struct.unpack('>IIBB', c[:10])
    if t == b'IDAT': idat += c
assert bd == 8 and ct == 2
raw = zlib.decompress(idat); bpp = 3; stride = w*3
prev = bytearray(stride); out = bytearray(); i = 0
for _ in range(h):
    f = raw[i]; line = bytearray(raw[i+1:i+1+stride]); i += 1+stride
    for x in range(stride):
        a = line[x-bpp] if x >= bpp else 0; b = prev[x]; c = prev[x-bpp] if x >= bpp else 0
        if f == 1: line[x] = (line[x]+a) & 255
        elif f == 2: line[x] = (line[x]+b) & 255
        elif f == 3: line[x] = (line[x]+(a+b)//2) & 255
        elif f == 4:
            pa, pb, pc = abs(b-c), abs(a-c), abs(a+b-2*c)
            pr = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
            line[x] = (line[x]+pr) & 255
    prev = line
    out += b'\0'
    for x in range(w): out += line[x*3:x*3+3] + b'\xff'
def ch(t, c): return struct.pack('>I', len(c)) + t + c + struct.pack('>I', zlib.crc32(t+c))
open(p, 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)) + ch(b'IDAT', zlib.compress(bytes(out), 9)) + ch(b'IEND', b''))
