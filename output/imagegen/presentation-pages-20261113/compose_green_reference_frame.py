"""Use the original green hardware and original UI as unchanged image layers."""
from pathlib import Path
import base64
import cairosvg

ROOT = Path(__file__).resolve().parent
FRAME = ROOT.parent / 'cover-assets-20261112' / 'phone-alert-white-transparent.png'
SCREEN = Path(r'C:\Users\jihwa\Downloads\도착했어_06_승강장현황.png')

def embed(path):
    return 'data:image/png;base64,' + base64.b64encode(path.read_bytes()).decode('ascii')

frame = embed(FRAME)
original = embed(SCREEN)
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1520" height="2900" viewBox="130 40 760 1450">
<defs>
  <clipPath id="hardware"><path d="M298 68 H726 A140 140 0 0 1 866 208 V1332 A140 140 0 0 1 726 1472 H298 A140 140 0 0 1 158 1332 V208 A140 140 0 0 1 298 68 Z M151 345 h10 v56 h-10 Z M151 444 h10 v101 h-10 Z M151 560 h10 v110 h-10 Z M861 488 h12 v166 h-12 Z"/></clipPath>
  <clipPath id="screen"><rect x="188" y="100" width="646" height="1337" rx="111"/></clipPath>
  <clipPath id="island"><rect x="412" y="123" width="198" height="56" rx="28"/></clipPath>
  <clipPath id="original-display"><rect x="44" y="44" width="1166" height="2528" rx="140"/></clipPath>
</defs>
<!-- Retain the exact green metal rim, highlights and side buttons from the reference asset. -->
<g clip-path="url(#hardware)"><image width="1024" height="1536" xlink:href="{frame}"/></g>
<g clip-path="url(#screen)">
  <rect x="188" y="100" width="646" height="1337" fill="#f5faf7"/>
  <!-- Reuse the complete original UI, without redrawing or regenerating any Korean text. -->
  <svg x="188" y="100" width="646" height="1337" viewBox="42 42 1170 2532" preserveAspectRatio="xMidYMid meet"><g clip-path="url(#original-display)"><image width="1254" height="2616" xlink:href="{original}"/></g></svg>
</g>
<!-- Reuse the pill-shaped camera cutout from the exact reference frame. -->
<g clip-path="url(#island)"><image width="1024" height="1536" xlink:href="{frame}"/></g>
<rect x="440" y="1416" width="144" height="6" rx="3" fill="#10271b"/>
</svg>'''
target = ROOT / '04-platform-exact-green-frame'
target.with_suffix('.svg').write_text(svg, encoding='utf-8')
cairosvg.svg2png(bytestring=svg.encode('utf-8'), write_to=str(target.with_suffix('.png')))
cairosvg.svg2png(bytestring=svg.encode('utf-8'), write_to=str(ROOT / '04-platform-green-preview.png'), output_width=456, output_height=870)
print(target.with_suffix('.png'))
