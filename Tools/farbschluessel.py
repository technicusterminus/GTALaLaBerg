"""Sucht den Schluessel, mit dem stadtoberflaeche.gdshaderinc Hausgrundfarben auf Anstriche verteilt."""
import json,math
from collections import Counter
d=json.load(open('Godot/daten/sektoren.json',encoding='utf-8'))
A=Counter();W=Counter()
for s in d['sektoren']:
    alt=s['id'] in('S_P0_N1','S_P0_P0','S_N1_N1')
    for a in s['abschnitte']:
        if a['a'] in('Wall','WandBlind') and a['n'].startswith('LoD2'):
            (A if alt else W)[tuple(a['c'])]+=a['i']
def key(c):
    p=[math.floor(x*255+.5) for x in c]; return p[0]*217+p[1]*437+p[2]*317
ZA=[.18,.30,.42,.54,.63,.82,.90,.96,1.0]; ZW=[.32,.52,.66,.76,.84,.94,1.0]
def cost(C,Z,K):
    n=sum(C.values()); b=[0]*len(Z)
    for c,w in C.items():
        t=(key(c)*K%1000)/1000
        b[next(i for i,z in enumerate(Z) if t<z)]+=w/n
    soll=[z-(Z[i-1] if i else 0) for i,z in enumerate(Z)]
    return max(abs(x-y) for x,y in zip(b,soll)),b
print(len(A),len(W))
best=sorted((max(cost(A,ZA,K)[0],cost(W,ZW,K)[0]),K) for K in range(1,1000) if math.gcd(K,1000)==1)[:3]
for q,K in best: print(K,round(q,3),[round(x,2) for x in cost(A,ZA,K)[1]],[round(x,2) for x in cost(W,ZW,K)[1]])
