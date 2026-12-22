"""Render the numerical holdout confusion matrix as an SVG for GitHub."""
import numpy as np
from reference import ROOT
rows=np.loadtxt(ROOT/'reports/predictions.csv',skiprows=1,delimiter=',',dtype=int)
m=np.zeros((10,10),int)
np.add.at(m,(rows[:,1],rows[:,2]),1)
out=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 490" width="800" height="490">',
     '<rect width="800" height="490" rx="16" fill="#101b2d"/>']
def label(x,y,s,size=14,color='#f2f6fb',align='middle'):
    out.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" font-family="sans-serif" text-anchor="{align}">{s}</text>')
label(34,56,'Digit recognition',26,align='start')
label(34,88,'Integer reference model',17,'#99afcb','start')
label(34,182,f'{np.trace(m)/m.sum():.2%}',48,'#5adfbd','start')
label(34,219,f'{np.trace(m)} correct / {m.sum()} holdout images',17,align='start')
label(34,296,'Rows show the true digit.',16,'#aec0d6','start')
label(34,323,'Columns show the prediction.',16,'#aec0d6','start')
label(34,404,'Correct prediction',15,'#5adfbd','start')
label(34,433,'Classification error',15,'#ff9c72','start')
for i in range(10):
    label(373+41*i,41,i)
    label(334,78+41*i,i)
    for j in range(10):
        v=m[i,j]
        fill=('#5adfbd' if i==j else '#ff9c72') if v else '#1d2d46'
        out.append(f'<rect x="{355+41*j}" y="{54+41*i}" width="36" height="36" rx="6" fill="{fill}"/>')
        if v: label(373+41*j,78+41*i,v,16,'#101b2d')
(ROOT/'docs/accuracy.svg').write_text('\n'.join(out+['</svg>']))
