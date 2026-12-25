#!/usr/bin/env python3
"""Builds assets/fonts/wildpixel.fnt + .png from the classic public-domain 5x7 LCD font,
trimmed to proportional widths."""
import os
from PIL import Image

# 5 column bytes per character, ASCII 32..126, bit 0 = top row
DATA = """
0000000000 00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649552250 0005030000
001C224100 0041221C00 082A1C2A08 08083E0808 0050300000 0808080808 0060600000 2010080402
3E5149453E 00427F4000 4261514946 2141454B31 1814127F10 2745454539 3C4A494930 0171090503
3649494936 064949291E 0036360000 0056360000 0008142241 1414141414 4122140800 0201510906
324979413E 7E1111117E 7F49494936 3E41414122 7F4141221C 7F49494941 7F09090101 3E41415132
7F0808087F 00417F4100 2040413F01 7F08142241 7F40404040 7F0204027F 7F0408107F 3E4141413E
7F09090906 3E4151215E 7F09192946 4649494931 01017F0101 3F4040403F 1F2040201F 7F2018207F
6314081463 0304780403 6151494543 00007F4141 0204081020 41417F0000 0402010204 4040404040
0001020400 2054545478 7F48444438 3844444420 384444487F 3854545418 087E090102 081454543C
7F08040478 00447D4000 2040443D00 007F102844 00417F4000 7C04180478 7C08040478 3844444438
7C14141408 081414187C 7C08040408 4854545420 043F444020 3C4040207C 1C2040201C 3C4030403C
4428102844 0C5050503C 4464544C44 0008364100 00007F0000 0041360800 0808040808
""".split()
assert len(DATA) == 95
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "fonts")
sheet = Image.new("RGBA", (16 * 8, 6 * 9), (0, 0, 0, 0))
lines = []
for i, hexa in enumerate(DATA):
    cols = list(bytes.fromhex(hexa))
    while cols and cols[0] == 0: cols.pop(0)
    while cols and cols[-1] == 0: cols.pop()
    if i + 32 in range(48, 58):  # digits share a width so numbers line up
        full = list(bytes.fromhex(hexa))
        cols = (cols + [0] * 5)[:5] if len(cols) == 5 else full
    x, y, w = (i % 16) * 8, (i // 16) * 9, max(1, len(cols))
    for cx, bits in enumerate(cols):
        for row in range(8):
            if bits >> row & 1:
                sheet.putpixel((x + cx, y + row), (255, 255, 255, 255))
    advance = 4 if i == 0 else w + 1
    lines.append(f"char id={i+32} x={x} y={y} width={w} height=8 xoffset=0 yoffset=1 xadvance={advance} page=0 chnl=15")
sheet.save(os.path.join(OUT, "wildpixel.png"))
with open(os.path.join(OUT, "wildpixel.fnt"), "w", newline="\n") as f:
    f.write('info face="WildPixel" size=8 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1\n')
    f.write(f"common lineHeight=10 base=8 scaleW={sheet.width} scaleH={sheet.height} pages=1 packed=0\n")
    f.write('page id=0 file="wildpixel.png"\n')
    f.write(f"chars count={len(lines)}\n" + "\n".join(lines) + "\n")
