#!/usr/bin/env python3
"""Generate deterministic SVG teaching diagrams from the approved asset specs."""
import html
import json
import math
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOC = ROOT / 'MATEMATIK_MACERA_EVRENI_ANA_PROJE_DOKUMANI.md'
OUT = ROOT / 'assets' / 'questions' / '2026.10.2'
bank = re.search(r'## Ek A\.[\s\S]*?```jsonl\n([\s\S]*?)\n```', DOC.read_text()).group(1)
rows = [json.loads(line) for line in bank.splitlines()]

def esc(value):
    return html.escape(str(value), quote=True)

def rect(x, y, w, h, fill='#eff8ef', stroke='#197960', radius=18):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{radius}" fill="{fill}" stroke="{stroke}" stroke-width="3"/>'

def text(x, y, value, size=26, color='#203e4a', anchor='middle', weight=700):
    return f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="Arial,sans-serif" font-size="{size}" font-weight="{weight}" fill="{color}">{esc(value)}</text>'

def line(x1, y1, x2, y2, color='#197960', width=5, dash=''):
    return f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="{width}" stroke-linecap="round" {f"stroke-dasharray={chr(34)}{dash}{chr(34)}" if dash else ""}/>'

def circle(x, y, r=15, fill='#ffca73'):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="#b46d34" stroke-width="2"/>'

def polygon(cx, cy, r, n):
    pts = ' '.join(f'{cx+math.cos(-math.pi/2+i*2*math.pi/n)*r:.1f},{cy+math.sin(-math.pi/2+i*2*math.pi/n)*r:.1f}' for i in range(n))
    return f'<polygon points="{pts}" fill="#b8e7d4" stroke="#197960" stroke-width="5" stroke-linejoin="round"/>'

def cards(values, labels=None, suffix=''):
    values = list(values)
    gap, width = 18, (720-(len(values)-1)*18)/len(values)
    parts = []
    for i, value in enumerate(values):
        x = 40+i*(width+gap)
        parts += [rect(x, 120, width, 210), text(x+width/2, 225, f'{value}{suffix}', min(48, int(width/3)))]
        if labels: parts.append(text(x+width/2, 365, labels[i], 22))
    return ''.join(parts)

def bars(values, labels=None):
    values = list(values)
    peak = max(values) or 1
    w = 620/len(values)
    parts = [line(75, 335, 730, 335, '#829b90', 3)]
    for i, value in enumerate(values):
        x = 90+i*w
        h = 220*value/peak
        parts += [rect(x, 335-h, w*.55, h, '#4ac8b0', '#197960', 4), text(x+w*.275, 325-h, value, 23)]
        if labels: parts.append(text(x+w*.275, 372, labels[i], 19))
    return ''.join(parts)

def fractions(parts, filled):
    counts = filled if isinstance(filled, list) else [filled]
    shapes = []
    for j, count in enumerate(counts):
        y = 100+j*(250/max(1,len(counts)))
        for i in range(parts):
            x = 60+i*610/parts
            shapes.append(rect(x, y, 610/parts-3, min(66, 210/max(1,len(counts))), '#4ac8b0' if i<count else '#ffffff', '#197960', 2))
        shapes.append(text(740, y+35, f'{count}/{parts}', 20, anchor='end'))
    return ''.join(shapes)

def clock(cx, cy, hour, minute, radius=75):
    a = (hour%12+minute/60)*math.pi/6-math.pi/2
    b = minute*math.pi/30-math.pi/2
    return circle(cx,cy,radius,'#fff8e9') + ''.join(text(cx+math.sin(i*math.pi/6)*radius*.77,cy-math.cos(i*math.pi/6)*radius*.77+7, i or 12, 17) for i in range(12)) + line(cx,cy,cx+math.cos(a)*radius*.48,cy+math.sin(a)*radius*.48,'#203e4a',7) + line(cx,cy,cx+math.cos(b)*radius*.68,cy+math.sin(b)*radius*.68,'#197960',5) + circle(cx,cy,5,'#203e4a')

def render(spec):
    kind = spec['kind']
    p = [rect(12,12,776,426,'#ffffff','#d9e9de',28)]
    if kind == 'numberLine':
        values=spec['values']; p += [line(90,240,710,240)]
        for i,v in enumerate(values):
            x=115+i*570/(len(values)-1);p += [line(x,223,x,257),text(x,300,v,31)]
    elif kind in {'barChart','lengthBars','lengthCompare','barChartClaims','categoryCountTable'}:
        values = spec.get('values',spec.get('areas',[])); p.append(bars(values,spec.get('labels')))
    elif kind in {'fractionBar','fractionBars','fractionChoice'}:
        p.append(fractions(spec['parts'],spec['filled']))
    elif kind == 'fractionSums':
        p.append(fractions(spec['parts'],[sum(pair) for pair in spec['pairs']]))
    elif kind in {'clockRow','analogClock'}:
        times=spec.get('times',[f"{spec['hour']:02d}:{spec['minute']:02d}"] if kind=='analogClock' else [])
        for i,t in enumerate(times):
            h,m=map(int,t.split(':'));cx=100+i*600/max(1,len(times)-1) if len(times)>1 else 400
            p.append(clock(cx,220,h,m,65 if len(times)>1 else 100))
            p.append(text(cx,355,t,22))
    elif kind in {'polygon','polygonRow','squareRow','basicShapeRow','solidRow','symmetryChoices','polygonVsOpen'}:
        shape_values=spec.get('sides',spec.get('labels',[]))
        count=len(shape_values) if isinstance(shape_values,list) else 1
        for i in range(count):
            cx=400 if count==1 else 110+i*580/(count-1)
            sides=spec.get('sides',[3,4,5,6])
            if kind in {'polygon','polygonRow'}:
                n=spec.get('sides',3) if kind=='polygon' else sides[i]
                p.append(polygon(cx,220,58,int(n)))
            elif kind=='squareRow':
                size=18+spec['sides'][i]*17
                p.append(rect(cx-size/2,220-size/2,size,size,'#b8e7d4','#197960',0))
            elif kind=='basicShapeRow':
                if i==0:p.append(circle(cx,220,52,'#b8e7d4'))
                elif i==1:p.append(polygon(cx,220,58,3))
                elif i==2:p.append(rect(cx-52,168,104,104,'#b8e7d4','#197960',0))
                else:p.append(rect(cx-65,180,130,80,'#b8e7d4','#197960',0))
            elif kind=='solidRow':
                if i==1:p.append(circle(cx,220,55,'#b8e7d4'))
                elif i==2:
                    p += [rect(cx-45,175,90,95,'#b8e7d4'),f'<ellipse cx="{cx}" cy="175" rx="45" ry="15" fill="#d2f0e1" stroke="#197960" stroke-width="3"/>',f'<ellipse cx="{cx}" cy="270" rx="45" ry="15" fill="#b8e7d4" stroke="#197960" stroke-width="3"/>']
                else:
                    width=85 if i==0 else 120
                    p += [rect(cx-width/2,180,width,85,'#b8e7d4','#197960',0),line(cx-width/2,180,cx-width/2+25,160),line(cx+width/2,180,cx+width/2+25,160),line(cx-width/2+25,160,cx+width/2+25,160),line(cx+width/2+25,160,cx+width/2+25,245),line(cx+width/2,265,cx+width/2+25,245)]
            elif kind=='symmetryChoices':
                if i==0:p.append(rect(cx-48,172,96,96,'#b8e7d4','#197960',0))
                elif i==1:p.append(f'<path d="M {cx-40} 170 V 270 H {cx+40}" fill="none" stroke="#197960" stroke-width="14"/>')
                elif i==2:p.append(f'<path d="M {cx-52} 220 H {cx+30} M {cx+10} 195 L {cx+42} 220 L {cx+10} 245" fill="none" stroke="#197960" stroke-width="8"/>')
                else:p.append(f'<path d="M {cx-50} 255 Q {cx-5} 120 {cx+50} 230" fill="none" stroke="#197960" stroke-width="8"/>')
            else:
                if i==0:p.append(f'<path d="M {cx-55} 255 L {cx-5} 170 L {cx+50} 255" fill="none" stroke="#197960" stroke-width="7"/>')
                elif i in (1,2):p.append(polygon(cx,220,58,3 if i==1 else 4))
                else:p.append(f'<path d="M {cx-55} 255 L {cx-5} 170 L {cx+50} 255" fill="none" stroke="#197960" stroke-width="7"/>')
            if 'labels' in spec:p.append(text(cx,350,spec['labels'][i],18))
            elif kind=='squareRow':p.append(text(cx,350,f"{spec['sides'][i]} cm",20))
    elif kind in {'groupAddition','operationScene','equalGroups','equalGroupsContrast','equalShareContrast','equalObjects'}:
        groups=spec.get('groups',spec.get('counts',spec.get('objects',[])))
        if kind=='equalGroups':groups=[spec['perGroup']]*spec['groups']
        if kind=='equalObjects':
            colors={'mavi':'#4f9fe6','kırmızı':'#e66c67','sarı':'#e5c14f'}
            for i,(color,length) in enumerate(groups):
                cx=90+i*620/(len(groups)-1)
                p += [rect(cx-60,155,120,130,'#ffffff','#a5d5bb'),rect(cx-24,210-length*12,48,length*24,colors.get(color,'#4f9fe6'),'#203e4a',5),text(cx,335,f'{color} {length}',15)]
            return '<svg xmlns="http://www.w3.org/2000/svg" width="800" height="450" viewBox="0 0 800 450" role="img" aria-label="'+esc(spec['altText'])+'">'+''.join(p)+'</svg>\n'
        for i,g in enumerate(groups):
            count=g if isinstance(g,int) else sum(g)
            cx=400 if len(groups)==1 else 90+i*620/(len(groups)-1)
            p.append(rect(cx-63,145,126,150,'#f1faf5','#a5d5bb'))
            if kind=='equalShareContrast' and isinstance(g,list):
                for j,part in enumerate(g):
                    p.append(rect(cx-50+j*(100/len(g)),180,96/len(g),80,'#ffffff','#a5d5bb',2))
                    for k in range(min(part,3)):p.append(circle(cx-45+j*(100/len(g))+k*12,220,5))
            else:
                for j in range(min(count,9)):p.append(circle(cx-35+(j%3)*35,185+(j//3)*35,12))
            p.append(text(cx,345,str(count),22))
    elif kind in {'sequenceBoxes','moneyRow','placeValueChart','placeValueAddition','placeValueOperationScene','multiplicationSteps','divisionParts','meterRuler','probabilitySpectrum','algorithmFlow','balanceEquation'}:
        values=spec.get('values',spec.get('labels',spec.get('digits',spec.get('numbers',spec.get('factors',spec.get('steps',[]))))))
        if kind=='moneyRow':p.append(cards(values,suffix=' TL'))
        elif kind=='meterRuler':p.append(cards([spec['meters'],'=',spec['meters']*100],suffix=''))
        elif kind=='divisionParts':p.append(cards([spec['dividend'],'÷',spec['divisor'],'=',spec['quotient']],['bölünen','','bölen','','bölüm']))
        elif kind=='balanceEquation':p.append(cards([*spec['left'],'=',spec['right']]))
        elif kind=='algorithmFlow':p.append(cards([spec['input'],*values,'?']))
        elif kind=='placeValueAddition':p.append(cards([spec['augend'],'+',spec['addend']]))
        elif kind=='multiplicationSteps':p.append(cards([spec['factors'][0],'×',spec['factors'][1],'=',sum(spec['partials'])]))
        elif kind=='placeValueChart':p.append(cards(spec['digits'],['milyon','yüz bin','on bin','bin','yüz','on','bir'][-len(spec['digits']):]))
        else:p.append(cards(['?' if v is None else v for v in values]))
    elif kind in {'directionGrid','gridRectangle'}:
        rows=spec.get('rows',3);cols=spec.get('columns',3);size=min(52,250/max(rows,cols))
        for y in range(rows):
            for x in range(cols):p.append(rect(400-cols*size/2+x*size,95+y*size,size-2,size-2,'#d2f0e1','#80b9a2',1))
        if 'start' in spec:
            sx,sy=spec['start'];tx,ty=spec['target'];p += [text(400-cols*size/2+(sx+.5)*size,95+(sy+.65)*size,'●',30),text(400-cols*size/2+(tx+.5)*size,95+(ty+.65)*size,'★',30)]
    elif kind=='gridAreaRow':
        for i,area in enumerate(spec['areas']):
            cx=90+i*190
            columns=max(1,int(math.sqrt(area)))
            rows=math.ceil(area/columns)
            for n in range(area):p.append(rect(cx+(n%columns)*24,170+(n//columns)*24,22,22,'#b8e7d4','#197960',1))
            p.append(text(cx+55,350,f'{area} birim²',18))
    elif kind in {'ray','symmetryAxis','inverseRectangle','geometryTools'}:
        if kind=='ray':p += [line(130,220,660,220),circle(130,220,9,'#203e4a'),text(680,230,'➜',45)]
        elif kind=='symmetryAxis':p += [rect(290,105,220,220,'#d2f0e1'),line(400,75,400,355,'#dd7245',5,'12 8')]
        elif kind=='inverseRectangle':p += [rect(230,110,340,210,'#d2f0e1'),text(400,95,f"Çevre: {spec['perimeter']} cm",24),text(195,225,f"{spec['knownSide']} cm",20)]
        else:
            for i,label in enumerate(spec['labels']):
                cx=110+i*190
                p.append(rect(cx-70,125,140,185,'#f1faf5','#a5d5bb'))
                if label=='cetvel':p += [rect(cx-52,215,104,22,'#ffca73','#b46d34',2),*[line(cx-45+j*12,215,cx-45+j*12,228,'#b46d34',2) for j in range(8)]]
                elif label=='iletki':p += [f'<path d="M {cx-54} 245 A 54 54 0 0 1 {cx+54} 245 Z" fill="#ffca73" stroke="#b46d34" stroke-width="4"/>',line(cx-54,245,cx+54,245,'#b46d34',3)]
                elif label=='pergel':p += [line(cx,155,cx-40,258,'#203e4a',6),line(cx,155,cx+40,258,'#203e4a',6),circle(cx,155,6,'#ffca73')]
                else:p.append(f'<path d="M {cx-54} 260 L {cx+50} 260 L {cx-54} 160 Z" fill="#ffca73" stroke="#b46d34" stroke-width="4"/>')
                p.append(text(cx,350,label,18))
    else:
        raise ValueError(f'Çizim türü uygulanmadı: {kind}')
    return '<svg xmlns="http://www.w3.org/2000/svg" width="800" height="450" viewBox="0 0 800 450" role="img" aria-label="'+esc(spec['altText'])+'">'+''.join(p)+'</svg>\n'

OUT.mkdir(parents=True, exist_ok=True)
created=0
for row in rows:
    if row['assetSpec']:
        path=OUT / (row['assetId']+'.svg')
        path.write_text(render(row['assetSpec']))
        created+=1
assert created==100
print(f'{created} SVG oluşturuldu: {OUT}')
