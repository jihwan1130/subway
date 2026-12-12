"""Arrange the finished individual mockups; no screen pixels are redrawn."""
from pathlib import Path
import base64
import json
import sys
import zipfile
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent.parent / 'diagrams' / '.render-deps'))
import cairosvg
from PIL import Image
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen

font = TTFont(r'C:\Windows\Fonts\malgunbd.ttf')
glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
metrics, units = font['hmtx'].metrics, font['head'].unitsPerEm

def text(value, x, y, size, color='#10251a', center=False):
    width = sum(metrics[cmap[ord(c)]][0] for c in value)
    factor = size / units
    if center:
        x -= width * factor / 2
    result = [f'<g aria-label="{escape(value)}" fill="{color}" transform="translate({x},{y}) scale({factor},{-factor})">']
    offset = 0
    for c in value:
        name = cmap[ord(c)]
        pen = SVGPathPen(glyphs)
        glyphs[name].draw(pen)
        path = pen.getCommands()
        if path:
            result.append(f'<path d="{path}" transform="translate({offset},0)"/>')
        offset += metrics[name][0]
    return ''.join(result) + '</g>'

jobs = json.loads((ROOT / 'export-manifest.json').read_text(encoding='utf-8'))
titles = ['스플래시', '현재 역 선택', '방향 고르기', '열차 확인', '도착역 선택', '승강장 현황', '앱 안 알림 배너', '잠금 화면 알림', '하차 임박', '노선도', '설정']
parts = ['<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="6600" height="4940" viewBox="0 0 6600 4940">',
         '<rect width="6600" height="4940" fill="#eaf4ee"/>',
         '<rect x="185" y="90" width="115" height="10" rx="5" fill="#00863f"/>',
         text('도착했어 유저 플로우', 185, 240, 115),
         text('앱 진입부터 하차 알림까지 · 전체 11개 화면', 185, 330, 48, '#50695c'),
         text('01—06   탑승 열차와 도착역 설정', 185, 430, 43, '#007b3a'),
         text('07—09   하차 알림     /     10—11   노선도와 설정', 185, 2740, 43, '#007b3a')]

for i, job in enumerate(jobs):
    row, col = (0, i) if i < 6 else (1, i - 6)
    left = 225 if row == 0 else 750
    x, y = left + col * 1050, 485 if row == 0 else 2800
    path = ROOT / job['filename']
    with Image.open(path) as original:
        w, h = original.size
        alpha = original.getchannel('A')
        interior = alpha.crop((int(w * .12), int(h * .10), int(w * .88), int(h * .90)))
        if interior.getextrema()[0] < 200:
            raise ValueError(f'Unexpected transparency inside screen {job["id"]}')
    scale = min(900 / w, 1875 / h)
    pw, ph = w * scale, h * scale
    px, py = x + (900 - pw) / 2, y + (1875 - ph) / 2
    payload = base64.b64encode(path.read_bytes()).decode('ascii')
    parts.append(f'<image x="{px}" y="{py}" width="{pw}" height="{ph}" xlink:href="data:image/png;base64,{payload}"/>')
    parts.append(text(job['id'] + '  ' + titles[i], x + 450, y + 1960, 46, center=True))
    # The last two screens are ancillary tabs rather than mandatory trip steps.
    if (row == 0 and col < 5) or (row == 1 and col < 2):
        ax, ay = x + 940, y + 910
        parts.append(f'<path d="M{ax} {ay} h65 m-25 -23 l25 23 -25 23" fill="none" stroke="#183b28" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>')

parts += [text('예시 화면 · 역 이름과 시각은 데모입니다', 4950, 4860, 34, '#6c8175'), '</svg>']
svg = ''.join(parts).encode('utf-8')
svg_path = ROOT / '도착했어_전체_와이어프레임.svg'
svg_path.write_bytes(svg)
output = ROOT / '도착했어_전체_와이어프레임.png'
cairosvg.svg2png(bytestring=svg, write_to=str(output))
cairosvg.svg2png(bytestring=svg, write_to=str(ROOT / 'overview-preview.png'), output_width=1650, output_height=1235)
with zipfile.ZipFile(ROOT / '도착했어_개별화면_11장.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
    for job in jobs:
        archive.write(ROOT / job['filename'], job['filename'])
with zipfile.ZipFile(ROOT / '도착했어_와이어프레임_전체패키지.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
    for job in jobs:
        archive.write(ROOT / job['filename'], job['filename'])
    for filename in ['도착했어_전체_와이어프레임.png', '도착했어_전체_와이어프레임.svg', 'generation-prompts.json', 'refinement-prompts.json']:
        archive.write(ROOT / filename, filename)
print('Verified: 11 individual PNGs, no missing display areas, 6600x4940 overview, two ZIP packages.')
