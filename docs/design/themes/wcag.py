import colorsys
def rgb(h):
    h=h.lstrip('#'); a=1.0
    if '@' in h: h,al=h.split('@'); a=float(al)
    if len(h)==8: a=int(h[6:8],16)/255; h=h[:6]
    return [int(h[i:i+2],16)/255 for i in (0,2,4)],a
def hx(c): return '#%02X%02X%02X'%tuple(round(max(0,min(1,v))*255) for v in c)
def flatten(layers):
    out=None
    for l in layers:
        c,a=rgb(l)
        if out is None: out=c; continue
        out=[c[i]*a+out[i]*(1-a) for i in range(3)]
    return hx(out)
def lum(h):
    c,_=rgb(h); f=lambda v: v/12.92 if v<=0.03928 else ((v+0.055)/1.055)**2.4
    return 0.2126*f(c[0])+0.7152*f(c[1])+0.0722*f(c[2])
def cr(fg,layers):
    if isinstance(layers,str): layers=[layers]
    bg=flatten(layers); c,a=rgb(fg)
    if a<1: fg=flatten([bg,fg])
    la,lb=lum(fg),lum(bg); return (max(la,lb)+0.05)/(min(la,lb)+0.05)
def hls(h,l,s): return hx(colorsys.hls_to_rgb(h/360,l,s))
def solve(h,s,ok,lighter_first):
    Ls=[i/1000 for i in range(1001)]
    for L in (reversed(Ls) if lighter_first else Ls):
        c=hls(h,L,s)
        if ok(c): return c
    raise ValueError(f'no solution h={h} s={s}')
def dim(fg,bg):
    a,_=rgb(fg); b,_=rgb(bg); return hx([(a[i]+b[i])/2 for i in range(3)])
