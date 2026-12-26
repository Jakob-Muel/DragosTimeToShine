"""Writes the menu pictures as SVG files.  icons.py ASSET_DIR"""
import sys
O='#24163f'
def grad(id,a,b,x2=0,y2=1): return f'<linearGradient id="{id}" x1="0" y1="0" x2="{x2}" y2="{y2}"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
def ball(id,a,b,c): return f'<radialGradient id="{id}" cx="0.36" cy="0.30" r="0.80"><stop offset="0" stop-color="{a}"/><stop offset="0.5" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></radialGradient>'
CREAM=grad('c','#ffffff','#e6d3ae')
S=f'stroke="{O}" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round"'
HEART='M32 55 C10 39 6 29 8 20 C10 10 24 7 32 19 C40 7 54 10 56 20 C58 29 54 39 32 55 Z'
STAR='M32 5 C34 22 42 30 59 32 C42 34 34 42 32 59 C30 42 22 34 5 32 C22 30 30 22 32 5 Z'
ICONS=dict(
berry=(ball('b','#ffa08c','#ee3b35','#94122f')+grad('l','#9be25a','#2f8a35',1,1),
 f'<path d="M32 19 C38 11 53 13 57 27 C61 43 47 60 38 59 C34 58 30 58 26 59 C17 60 3 43 7 27 C11 13 26 11 32 19 Z" fill="url(#b)" {S}/><path d="M32 19 C31 14 32 9 35 5" fill="none" stroke="{O}" stroke-width="6" stroke-linecap="round"/><path d="M32 19 C31 14 32 9 35 5" fill="none" stroke="#8a5638" stroke-width="2.6" stroke-linecap="round"/><path d="M35 15 C38 5 48 3 55 6 C52 15 44 18 35 15 Z" fill="url(#l)" {S}/><ellipse cx="19" cy="28" rx="5.5" ry="7.5" transform="rotate(28 19 28)" fill="#ffffff" fill-opacity="0.75"/>'),
brush=(grad('h','#ffcf7a','#b8682a')+grad('t','#ffffff','#a9d8f5'),
 f'<g transform="rotate(40 32 32)"><rect x="27" y="29" width="10" height="33" rx="5" fill="url(#h)" {S}/><path d="M15 6 L20 9 L24 5 L28 9 L32 5 L36 9 L40 5 L44 9 L49 6 L48 24 L16 24 Z" fill="url(#t)" {S}/><rect x="12" y="20" width="40" height="13" rx="6" fill="url(#h)" {S}/><rect x="17" y="22.5" width="22" height="3" rx="1.5" fill="#ffffff" fill-opacity="0.7"/></g>'),
wing=(grad('w','#ffd27a','#ee5a2c',.6,1)+grad('a','#7ff0dc','#1c8f88'),
 f'<path d="M12 56 C10 34 16 14 30 6 C42 6 54 14 60 28 C54 27 49 29 47 34 C41 32 36 35 34 41 C28 40 22 46 12 56 Z" fill="url(#w)" {S}/><path d="M12 56 C10 34 16 14 30 6 M30 6 C40 14 45 24 47 34 M30 6 C33 18 35 30 34 41" fill="none" stroke="{O}" stroke-width="7.5" stroke-linecap="round"/><path d="M12 56 C10 34 16 14 30 6 M30 6 C40 14 45 24 47 34 M30 6 C33 18 35 30 34 41" fill="none" stroke="url(#a)" stroke-width="3.6" stroke-linecap="round"/>'),
cup=(grad('g','#fff3a0','#e08a12',1,1)+grad('f','#8a5a3a','#4a2a24'),
 f'<path d="M17 14 C4 12 4 32 20 34 M47 14 C60 12 60 32 44 34" fill="none" stroke="{O}" stroke-width="9"/><path d="M17 14 C4 12 4 32 20 34 M47 14 C60 12 60 32 44 34" fill="none" stroke="#f2b52e" stroke-width="3.6"/><path d="M28 38 L36 38 L38 50 L26 50 Z" fill="#d9860f" {S}/><path d="M15 7 L49 7 C50 28 44 41 32 41 C20 41 14 28 15 7 Z" fill="url(#g)" {S}/><rect x="18" y="49" width="28" height="10" rx="3" fill="url(#f)" {S}/><path d="M22 12 C22 22 24 29 28 34" fill="none" stroke="#ffffff" stroke-opacity="0.85" stroke-width="4" stroke-linecap="round"/>'),
run=(CREAM,
 ''.join(f'<ellipse cx="{x}" cy="{y}" rx="{a}" ry="{b}" transform="rotate({r} {x} {y})" fill="url(#c)" {S}/>' for x,y,a,b,r in((11,29,6,8.5,-24),(24,15,6.5,9.5,-8),(40,15,6.5,9.5,8),(53,29,6,8.5,24)))+f'<path d="M32 29 C42 29 52 42 50 50 C48 59 39 55 32 55 C25 55 16 59 14 50 C12 42 22 29 32 29 Z" fill="url(#c)" {S}/>'),
dice=(grad('a','#ffffff','#e9dcff')+grad('d','#d9c4f5','#a786d8')+grad('e','#b698e6','#7f5cc0'),
 f'<path d="M32 5 L57 18 L32 32 L7 18 Z" fill="url(#a)" {S}/><path d="M7 18 L32 32 L32 60 L7 46 Z" fill="url(#d)" {S}/><path d="M57 18 L32 32 L32 60 L57 46 Z" fill="url(#e)" {S}/><g fill="{O}"><ellipse cx="32" cy="18" rx="5" ry="3"/><ellipse cx="15" cy="31" rx="2.8" ry="3.8"/><ellipse cx="24" cy="47" rx="2.8" ry="3.8"/><ellipse cx="40" cy="36" rx="2.8" ry="3.8"/><ellipse cx="44.5" cy="42" rx="2.8" ry="3.8"/><ellipse cx="49" cy="48" rx="2.8" ry="3.8"/></g>'),
den=(grad('s','#f4eefc','#9a8fae')+grad('k','#120a22','#4a2f6a'),
 f'<path d="M5 57 L5 35 C5 17 17 6 32 6 C47 6 59 17 59 35 L59 57 Z" fill="url(#s)" {S}/><path d="M18 57 L18 37 C18 26 24 20 32 20 C40 20 46 26 46 37 L46 57 Z" fill="url(#k)" {S}/><path d="M6 40 L17 40 M10 21 L21 28 M24 8 L27 20 M40 8 L37 20 M54 21 L43 28 M58 40 L47 40" stroke="{O}" stroke-width="2.4"/>'),
build=(grad('h','#ffcf7a','#b8682a')+grad('m','#f2f6ff','#8b97b8'),
 f'<g transform="rotate(38 32 32)"><rect x="27" y="22" width="10" height="39" rx="5" fill="url(#h)" {S}/><path d="M13 7 L45 7 C52 8 56 13 57 20 C52 17 48 18 45 24 L13 24 Z" fill="url(#m)" {S}/><rect x="17" y="10.5" width="24" height="3" rx="1.5" fill="#ffffff" fill-opacity="0.8"/></g>'),
turn=(CREAM,f'<path d="M47 45 A20 20 0 1 1 49 22" fill="none" stroke="{O}" stroke-width="14" stroke-linecap="round"/><path d="M59 7 L58 31 L36 25 Z" fill="url(#c)" {S}/><path d="M47 45 A20 20 0 1 1 49 22" fill="none" stroke="#fff4dc" stroke-width="7" stroke-linecap="round"/>'),
remove=(grad('c','#ffffff','#cfd6ea'),
 f'<path d="M24 14 L26 6 L38 6 L40 14" fill="none" {S}/><path d="M13 21 L51 21 L47 58 L17 58 Z" fill="url(#c)" {S}/><rect x="8" y="12" width="48" height="10" rx="4" fill="url(#c)" {S}/><path d="M25 29 L26.5 50 M39 29 L37.5 50 M32 29 L32 50" fill="none" stroke="{O}" stroke-width="3.6" stroke-linecap="round"/>'),
done=(CREAM,f'<path d="M7 34 L16 24 L27 35 L49 10 L58 20 L27 54 Z" fill="url(#c)" {S}/>'),
flame=(grad('a','#ffc65c','#e23c1c')+grad('b','#fffbd0','#ffc02e'),
 f'<path d="M34 4 C36 16 53 24 53 42 C53 54 43 60 32 60 C21 60 11 54 11 41 C11 31 18 26 20 17 C25 20 27 24 28 28 C32 22 35 14 34 4 Z" fill="url(#a)" {S}/><path d="M33 31 C35 38 43 41 43 48 C43 54 38 56 32 56 C26 56 21 53 21 47 C21 42 25 40 26 36 C29 38 30 40 31 42 C33 39 34 35 33 31 Z" fill="url(#b)"/>'),
orbs=(ball('o','#fffbd0','#ffa52e','#d2401c'),
 f'<circle cx="32" cy="32" r="21" fill="none" stroke="{O}" stroke-width="9"/><circle cx="32" cy="32" r="21" fill="none" stroke="#ffd27a" stroke-width="3.5"/>'+''.join(f'<circle cx="{x}" cy="{y}" r="10" fill="url(#o)" {S}/>' for x,y in((32,12),(14.7,42),(49.3,42)))),
gust=(grad('g','#ffffff','#9fe0f5'),
 ''.join(f'<path d="{d}" fill="none" stroke="{O}" stroke-width="13" stroke-linecap="round"/>' for d in('M7 24 L38 24 C50 24 50 9 39 9 C33 9 31 13 32 17','M7 38 L50 38 C62 38 60 54 49 54 C43 54 41 50 42 47','M13 52 L29 52'))+''.join(f'<path d="{d}" fill="none" stroke="#c9f0fb" stroke-width="6" stroke-linecap="round"/>' for d in('M7 24 L38 24 C50 24 50 9 39 9 C33 9 31 13 32 17','M7 38 L50 38 C62 38 60 54 49 54 C43 54 41 50 42 47','M13 52 L29 52'))),
bolt=(grad('b','#fffbc0','#ffb01e'),f'<path d="M36 4 L12 36 L28 36 L22 60 L52 25 L35 25 L46 4 Z" fill="url(#b)" {S}/>'),
magnet=(grad('r','#ff8a70','#c8203a'),
 f'<path d="M10 8 L25 8 L25 33 C25 43 39 43 39 33 L39 8 L54 8 L54 34 C54 64 10 64 10 34 Z" fill="url(#r)" {S}/><path d="M10 8 L25 8 L25 19 L10 19 Z M39 8 L54 8 L54 19 L39 19 Z" fill="#f2f6ff" {S}/>'),
pause=(CREAM,f'<rect x="13" y="9" width="14" height="46" rx="5" fill="url(#c)" {S}/><rect x="37" y="9" width="14" height="46" rx="5" fill="url(#c)" {S}/>'),
play=(CREAM,f'<path d="M16 8 L54 32 L16 56 Z" fill="url(#c)" {S}/>'),
jump=(CREAM,f'<path d="M32 6 L56 32 L43 32 L43 56 L21 56 L21 32 L8 32 Z" fill="url(#c)" {S}/>'),
heart=(ball('h','#ffc0dc','#f4468f','#a01560'),f'<path d="{HEART}" fill="url(#h)" {S}/><ellipse cx="20" cy="21" rx="4" ry="6" transform="rotate(35 20 21)" fill="#ffffff" fill-opacity="0.8"/>'),
spark=(ball('s','#ffffff','#7fe6ff','#1f8fd0'),f'<path d="{STAR}" fill="url(#s)" {S}/>'),
coin=(ball('g','#fffbd0','#ffc933','#c0700c')+grad('r','#fff0a0','#d07f10'),
 f'<circle cx="32" cy="32" r="27" fill="url(#r)" {S}/><circle cx="32" cy="32" r="20" fill="url(#g)" stroke="#b86a08" stroke-width="2"/><path d="M32 18 L36 28 L46 32 L36 36 L32 46 L28 36 L18 32 L28 28 Z" fill="#fff6c0" stroke="#b86a08" stroke-width="2" stroke-linejoin="round"/>'),
)
if __name__=='__main__':
    for name,(defs,body) in ICONS.items():
        open(f'{sys.argv[1]}/ui_{name}.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64"><defs>{defs}</defs>{body}</svg>\n')
