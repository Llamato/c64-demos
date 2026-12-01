import zlib, struct, sys
def load_png(path):
    d = open(path,'rb').read()
    assert d[:8] == b'\x89PNG\r\n\x1a\n'
    pos = 8; idat = b''; w=h=bd=ct=None; plte=None; trns=None
    while pos < len(d):
        ln = struct.unpack('>I', d[pos:pos+4])[0]; typ = d[pos+4:pos+8]; body = d[pos+8:pos+8+ln]
        if typ == b'IHDR':
            w,h,bd,ct = struct.unpack('>IIBB', body[:10])
        elif typ == b'IDAT': idat += body
        elif typ == b'PLTE': plte = body
        elif typ == b'tRNS': trns = body
        pos += 12+ln
    raw = zlib.decompress(idat)
    ch = {0:1,2:3,3:1,4:2,6:4}[ct]
    bpp = ch*(bd//8); stride = w*bpp
    out = bytearray(); prev = bytearray(stride)
    p = 0
    for y in range(h):
        f = raw[p]; p+=1
        line = bytearray(raw[p:p+stride]); p+=stride
        if f==1:
            for i in range(bpp,stride): line[i]=(line[i]+line[i-bpp])&0xff
        elif f==2:
            for i in range(stride): line[i]=(line[i]+prev[i])&0xff
        elif f==3:
            for i in range(stride):
                a = line[i-bpp] if i>=bpp else 0
                line[i]=(line[i]+((a+prev[i])>>1))&0xff
        elif f==4:
            for i in range(stride):
                a = line[i-bpp] if i>=bpp else 0
                b = prev[i]; c = prev[i-bpp] if i>=bpp else 0
                pp = a+b-c; pa,pb,pc = abs(pp-a),abs(pp-b),abs(pp-c)
                pr = a if (pa<=pb and pa<=pc) else (b if pb<=pc else c)
                line[i]=(line[i]+pr)&0xff
        out += line; prev = line
    # to RGB tuples
    px = []
    for y in range(h):
        row = []
        for x in range(w):
            if ct==3:
                idx = out[y*stride+x]
                row.append(tuple(plte[3*idx:3*idx+3]))
            elif ct==2:
                o=y*stride+x*3; row.append(tuple(out[o:o+3]))
            elif ct==6:
                o=y*stride+x*4; row.append(tuple(out[o:o+3]))
            elif ct==0:
                o=y*stride+x; row.append((out[o],out[o],out[o]))
            else:
                o=y*stride+x*2; g=out[o]; row.append((g,g,g))
        px.append(row)
    return px
if __name__ == '__main__':
    px = load_png(sys.argv[1])
    print('size', len(px[0]), len(px))
