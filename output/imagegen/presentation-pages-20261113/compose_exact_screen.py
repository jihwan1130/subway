"""Place the supplied original screenshot inside generated phone hardware."""
from pathlib import Path
import base64
import json
import shutil
import sys

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent.parent / 'diagrams' / '.render-deps'))
import cairosvg
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen

manifest = json.loads((ROOT / 'generation-prompts.json').read_text(encoding='utf-8'))
for page in manifest['pages']:
    shutil.copy2(page['source'], ROOT / (page['id'] + '.png'))
shutil.copy2(manifest['frame']['source'], ROOT / 'phone-hardware.png')

def data(path):
    return 'data:image/png;base64,' + base64.b64encode(Path(path).read_bytes()).decode('ascii')

font = TTFont(r'C:\Windows\Fonts\malgunbd.ttf')
glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
metrics, units = font['hmtx'].metrics, font['head'].unitsPerEm

def status_text(value, x, y, size):
    scale = size / units
    parts = [f'<g fill="#111914" transform="translate({x},{y}) scale({scale},{-scale})">']
    offset = 0
    for char in value:
        name = cmap[ord(char)]
        pen = SVGPathPen(glyphs)
        glyphs[name].draw(pen)
        parts.append(f'<path d="{pen.getCommands()}" transform="translate({offset},0)"/>')
        offset += metrics[name][0]
    return ''.join(parts) + '</g>'

source = Path(r'C:\Users\jihwa\Downloads\도착했어_06_승강장현황.png')
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="876" height="1796" viewBox="0 0 876 1796">
<defs><clipPath id="display"><rect x="50" y="48" width="775" height="1700" rx="119"/></clipPath>
<radialGradient id="lens"><stop stop-color="#253851"/><stop offset=".5" stop-color="#0e1a27"/><stop offset="1" stop-color="#020605"/></radialGradient></defs>
<image width="876" height="1796" xlink:href="{data(ROOT / 'phone-hardware.png')}"/>
<g clip-path="url(#display)">
<rect x="50" y="48" width="775" height="1700" fill="#f5faf7"/>
<!-- The complete original screenshot is embedded, and its existing flat outline is outside the viewport. -->
<svg x="50" y="48" width="775" height="1700" viewBox="42 42 1170 2532" preserveAspectRatio="none">
<image width="1254" height="2616" xlink:href="{data(source)}"/>
</svg>
<rect x="327" y="72" width="222" height="58" rx="29" fill="#040706"/>
<circle cx="520" cy="101" r="12" fill="url(#lens)"/>
{status_text('9:41', 105, 112, 30)}
<g fill="#111914"><rect x="650" y="99" width="6" height="12" rx="2"/><rect x="661" y="94" width="6" height="17" rx="2"/><rect x="672" y="89" width="6" height="22" rx="2"/><rect x="683" y="84" width="6" height="27" rx="2"/></g>
<g fill="none" stroke="#111914" stroke-width="4.5" stroke-linecap="round"><path d="M704 92 Q716 81 728 92 M709 99 Q716 92 723 99"/></g><circle cx="716" cy="107" r="3" fill="#111914"/>
<rect x="744" y="86" width="42" height="25" rx="6" fill="none" stroke="#111914" stroke-width="2.5"/><rect x="749" y="91" width="31" height="15" rx="3" fill="#111914"/><rect x="789" y="94" width="3" height="9" rx="1.5" fill="#111914"/>
<rect x="306" y="1717" width="264" height="9" rx="4.5" fill="#111914"/>
</g></svg>'''
(ROOT / '03-platform-original-in-phone.svg').write_text(svg, encoding='utf-8')
cairosvg.svg2png(bytestring=svg.encode('utf-8'), write_to=str(ROOT / '03-platform-original-in-phone.png'), output_width=1752, output_height=3592)
cairosvg.svg2png(bytestring=svg.encode('utf-8'), write_to=str(ROOT / '03-platform-preview.png'), output_width=438, output_height=898)
print('Saved: two slides, exact-source phone SVG, 1752x3592 phone PNG, chat preview.')
