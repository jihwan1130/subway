"""Lay out the approved screen assets without redrawing their UI."""
from pathlib import Path
import base64
import shutil
import sys
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent / 'diagrams' / '.render-deps'))
import cairosvg
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen

SCREENS = ROOT / 'wireframes-redesign-20261112'
SPLASH = Path(r'C:\Users\jihwa\.codex\generated_images\01a1cb7b-2d7a-7832-9d37-c07b458f1d54\exec-81c02e64-b2c9-469a-95c8-f77ad1ef4701.png')
shutil.copy2(SPLASH, SCREENS / '00-splash.png')
font = TTFont(r'C:\Windows\Fonts\malgunbd.ttf')
glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
metrics, units = font['hmtx'].metrics, font['head'].unitsPerEm

def label(text, x, y, size, fill='#16201b', centered=False):
    width = sum(metrics[cmap[ord(c)]][0] for c in text)
    scale = size / units
    left = x - width * scale / 2 if centered else x
    result = [f'<g aria-label="{escape(text)}" fill="{fill}" transform="translate({left},{y}) scale({scale},{-scale})">']
    cursor = 0
    for c in text:
        name = cmap[ord(c)]
        pen = SVGPathPen(glyphs)
        glyphs[name].draw(pen)
        commands = pen.getCommands()
        if commands:
            result.append(f'<path d="{commands}" transform="translate({cursor},0)"/>')
        cursor += metrics[name][0]
    return ''.join(result) + '</g>'

items = [
    ('00-splash.png', '스플래시', '앱 시작', 985, 1596),
    ('01-line-and-station.png', '호선 · 현재 역 선택', '2호선 · 신도림', 948, 1659),
    ('02-next-station-direction.png', '가는 방향 선택', '다음 역을 보고 선택', 948, 1659),
    ('03-confirm-train.png', '탑승 열차 확인', '시각과 이동 구간 확인', 948, 1659),
    ('04-destination-search.png', '도착역 선택', '한 정거장 전 알림 설정', 948, 1659),
    ('05-platform-trip.png', '승강장', '현재 위치와 남은 여정', 948, 1659),
    ('06-line-display-map.png', '노선도', '전광판으로 현재 역 확인', 948, 1659),
    ('07-full-network-map.png', '전체 노선도', '확대 · 축소하며 둘러보기', 948, 1659),
    ('08-settings.png', '설정', '알림 · 소리 · 진동 · 권한', 948, 1659),
]
parts = ['<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="3300" height="6000" viewBox="0 0 3300 6000">', '<rect width="3300" height="6000" fill="#f4f8f5"/>']
parts += [label('도착했어', 165, 143, 80), label('스플래시부터 알림 설정까지, 전체 와이어프레임', 165, 218, 35, '#61716a'), '<rect x="165" y="262" width="100" height="9" rx="4.5" fill="#00a65c"/>']
for index, (filename, title, subtitle, iw, ih) in enumerate(items):
    col, row = index % 3, index // 3
    x, y = 100 + col * 1040, 330 + row * 1860
    parts.append(f'<rect x="{x}" y="{y}" width="1020" height="1820" rx="42" fill="#ffffff" stroke="#dce7e0" stroke-width="2"/>')
    # Only place original PNGs; preserve every existing UI pixel and proportion.
    scale = min(900 / iw, 1575 / ih)
    w, h = iw * scale, ih * scale
    px, py = x + (1020 - w) / 2, y + 45 + (1575 - h) / 2
    encoded = base64.b64encode((SCREENS / filename).read_bytes()).decode('ascii')
    parts.append(f'<image x="{px}" y="{py}" width="{w}" height="{h}" xlink:href="data:image/png;base64,{encoded}"/>')
    parts.append(label(f'{index + 1:02d}  {title}', x + 510, y + 1705, 43, centered=True))
    parts.append(label(subtitle, x + 510, y + 1763, 30, '#697970', centered=True))
parts.append('</svg>')
svg = ''.join(parts)
output = ROOT / 'wireframes-all-with-splash-20261113'
output.with_suffix('.svg').write_text(svg, encoding='utf-8')
cairosvg.svg2png(bytestring=svg.encode('utf-8'), write_to=str(output.with_suffix('.png')))
cairosvg.svg2png(bytestring=svg.encode('utf-8'), write_to=str(output.with_name(output.name + '-preview').with_suffix('.png')), output_width=1100, output_height=2000)
print(output.with_suffix('.png'))
