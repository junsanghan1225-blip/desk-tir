# 영어판 사전 만들기 도우미: 코드·data의 한국어 문장을 키로 뽑는다 (godot/i18n.gd와 같은 숫자 규칙). 사용: python3 tools/i18n_extract.py 출력.json
# 새 문장이 data/en.json에 없으면 번역해서 넣기. 실제 화면에서 빠진 문장은 I18N_LANG=en I18N_DUMP=파일 로 smoke.gd 실행.
import re, json, glob, sys
NUM = re.compile(r'([+-]?)(\d[\d,]*)(?: ?만 ?원?|(?=/[+-]?\d[\d,]* ?만))|\d[\d,.]*')
KO = re.compile(r'[가-힣]')
def key(s):
    out=[];at=0;i=0
    for m in NUM.finditer(s):
        out.append(s[at:m.start()]+'{%d}'%i); i+=1; at=m.end()
    out.append(s[at:]); return ''.join(out)
keys={}
SKIP={'i18n.gd','tests.gd','smoke.gd','fuzz.gd','demo_video.gd','margin.gd','_cap.gd','_demo.gd'}
lit=re.compile(r'"((?:[^"\\\n]|\\.)*)"')
for f in sorted(glob.glob('godot/*.gd')):
    if f.split('/')[-1] in SKIP: continue
    for ln in open(f):
        code=ln.split('#')[0] if '"' not in ln.split('#')[0][-1:] else ln
        for m in lit.finditer(ln):
            s=m.group(1)
            if not KO.search(s): continue
            # 주석 안 문자열 건너뛰기
            if '#' in ln[:m.start()] and ln[:m.start()].count('"')%2==0: continue
            s=s.encode().decode('unicode_escape').encode('latin1').decode('utf8') if '\\' in s else s
            s=re.sub(r'%[-+0-9.]*[dfi]','7',s).replace('%%','%')
            keys[key(s)]=f
def walk(o,f):
    if isinstance(o,str):
        if KO.search(o): keys[key(o)]=f
    elif isinstance(o,list):
        for x in o: walk(x,f)
    elif isinstance(o,dict):
        for k,v in o.items():
            if KO.search(k): keys[key(k)]=f
            walk(v,f)
for f in glob.glob('data/*.json'):
    if f.endswith('en.json'): continue
    walk(json.load(open(f)),f)
json.dump(keys,open(sys.argv[1],'w'),ensure_ascii=False,indent=0)
print(len(keys), sum(len(k) for k in keys))
