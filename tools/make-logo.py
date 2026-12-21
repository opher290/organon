import numpy as np, sys
from PIL import Image, ImageFilter
rng=np.random.default_rng(7)
N=1024
yy,xx=np.mgrid[0:N,0:N].astype(np.float32)

def strokes(n,Lr,Wr,seed,curve=True):
    r=np.random.default_rng(seed); H=np.zeros((N,N),np.float32)
    for _ in range(n):
        L=int(r.uniform(*Lr)); W=int(r.uniform(*Wr))
        u=np.linspace(-1,1,L)[:,None]; v=np.linspace(-1,1,W)[None,:]
        bend=r.uniform(-.25,.25)*(u**2)
        vv=v+bend
        prof=np.clip(1-vv**2,0,1)**0.6
        taper=np.clip(1-np.abs(u)**3,0,1)**0.5
        bristle=0.6+0.4*np.sin(vv*W*r.uniform(0.9,1.6)+r.uniform(0,6))*np.sin(u*r.uniform(2,6))*0+0.4*np.sin(vv*W*1.3+r.uniform(0,6)+u*2)
        bristle+= r.normal(0,0.08,(1,W))
        p=(prof*taper*bristle*r.uniform(0.7,1.0)).astype(np.float32)
        im=Image.fromarray((np.clip(p,0,1)*255).astype(np.uint8)).rotate(r.uniform(0,360),expand=True,resample=Image.BICUBIC)
        a=np.asarray(im,np.float32)/255
        h,w=a.shape; x=int(r.uniform(-w/2,N-w/2)); y=int(r.uniform(-h/2,N-h/2))
        x0,y0=max(x,0),max(y,0); x1,y1=min(x+w,N),min(y+h,N)
        if x1<=x0 or y1<=y0: continue
        sub=a[y0-y:y1-y,x0-x:x1-x]
        H[y0:y1,x0:x1]=np.maximum(H[y0:y1,x0:x1],sub*(0.35+0.65*r.random()) if False else sub)
    return H

from scipy.ndimage import gaussian_filter
def blur(a,r): return gaussian_filter(a.astype(np.float32),r)
def light(H,k=1.0,L=(-0.55,-0.65,0.5)):
    gy,gx=np.gradient(H); n=np.stack([-gx*k,-gy*k,np.ones_like(H)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True)
    l=np.array(L,np.float32); l/=np.linalg.norm(l); return n@l, n
def ramp(t,stops):
    t=np.clip(t,0,1); xs=[s[0] for s in stops]; out=np.zeros(t.shape+(3,),np.float32)
    for c in range(3): out[...,c]=np.interp(t,xs,[s[1][c] for s in stops])
    return out
def hexc(h): return tuple(int(h[i:i+2],16)/255 for i in (1,3,5))

paint=strokes(450,(160,420),(36,80),1)
fine=strokes(900,(60,160),(10,22),2)
tex=blur(paint*1.0+fine*0.12,1.2)

# ---- ground (teal paint)
s,_=light(tex,k=14)
s=(s-s.mean())/s.std()
g=ramp(0.5+s*0.22+ (blur(paint,18)-0.5)*0.15,[(0,hexc('#0b2a2a')),(0.5,hexc('#1a5750')),(1,hexc('#3b8b7c'))])
# vignette
cx=cy=N/2; rr=np.sqrt((xx-cx)**2+(yy-cy)**2)/ (N*0.72)
g*= (1-0.45*rr**2.2)[...,None]

# ---- frame: rounded rect SDF
R=150; m=N/2-4
def sdf_rr(inset):
    q=np.abs(xx-cx)-(m-R-inset); q2=np.abs(yy-cy)-(m-R-inset)
    return np.sqrt(np.maximum(q,0)**2+np.maximum(q2,0)**2)+np.minimum(np.maximum(q,q2),0)-R
d=-sdf_rr(0)  # depth inside outer edge, >=0 inside
def step(x,a,b): return np.clip((x-a)/(b-a),0,1)
def sm(t): return t*t*(3-2*t)
prof=(sm(step(d,0,10))*0.55+sm(step(d,10,24))*0.45 - sm(step(d,62,74))*0.9 + sm(step(d,74,80))*0.0)
prof+=0.06*np.sin(np.clip(d,14,60)/46*np.pi)  # crown
prof=np.where(d<0,0,prof)
grv=sm(step(d,74,82))*sm(1-step(d,84,92))  # inner groove dark mask
inner=sm(step(d,86,90))*sm(1-step(d,92,96))   # thin inner gold line
H=prof*20+ (blur(fine,1.2))*0.5*(prof>0.3)+inner*5
sl,_=light(H,k=0.9)
brushed=blur(strokes(500,(160,420),(3,7),5),0.7)
metal_t=0.5+ (sl-0.5)*0.95 + (brushed-0.3)*0.12
gold=ramp(metal_t,[(0,hexc('#2a1a08')),(0.25,hexc('#6e4a15')),(0.5,hexc('#b98a32')),(0.72,hexc('#e8c46c')),(0.9,hexc('#fff0b8')),(1,hexc('#ffffff'))])
inframe=((d>=0)&(d<=96)).astype(np.float32)
fm=np.clip(blur(inframe,1.0),0,1)
# groove darkness
gold*= (1-0.7*grv)[...,None]
# frame over ground; ground inside the frame inset by shadow
shadow=blur((d>=88).astype(np.float32),10)  # inner shadow cast on ground near frame
g*= (1-0.45*(1-np.clip(blur(sm(step(d,90,150)),4),0,1)))[...,None]
img=g*(1-fm[...,None])+gold*fm[...,None]
# outer drop of outer dark rim
rim=sm(1-step(d,0,3))*(d>=0)
img*=(1-0.5*rim)[...,None]

# corner rivets
def rivet(img,px,py,r=15):
    dd=np.sqrt((xx-px)**2+(yy-py)**2); h=np.sqrt(np.clip(1-(dd/r)**2,0,1))
    sl,_=light(h*r*0.9,k=0.7); t=0.5+(sl-0.5)*1.3
    c=ramp(t,[(0,hexc('#2a1a08')),(0.3,hexc('#7a5418')),(0.6,hexc('#d2a448')),(0.85,hexc('#fff0b8')),(1,(1,1,1))])
    sh=blur((dd<r+2).astype(np.float32),2.5); sh=np.roll(sh,(3,3),(0,1))
    img*= (1-0.45*sh*(dd>=r))[...,None]
    msk=np.clip(r+1-dd,0,1)[...,None]; return img*(1-msk)+c*msk
for sx in (-1,1):
    for sy in (-1,1):
        px=cx+sx*(m-R*0.30-6) ; py=cy+sy*(m-R*0.30-6)
        # place on frame plateau diagonal at ~ depth 40
        k=(m-40-R)/ (np.sqrt(2)); 
        px=cx+sx*((m-R)+ (R-40)/np.sqrt(2)); py=cy+sy*((m-R)+(R-40)/np.sqrt(2))
        img=rivet(img,px,py)

# ---- orb
ox,oy=cx,cy+4; Ro=262; Ri=206
rr=np.sqrt((xx-ox)**2+(yy-oy)**2)
# drop shadow on ground
sh=blur((rr<Ro+6).astype(np.float32),16); sh=np.roll(sh,(14,10),(0,1))
img*=(1-0.55*sh*(rr>=Ro-4))[...,None]
# ring (torus-like)
t=np.clip((rr-Ri)/(Ro-Ri),0,1)
ringH=np.sqrt(np.clip(1-((t-0.5)*2)**2,0,1))*(1-0.12*sm(step(t,0.85,1)))
ringH=ringH*24+blur(fine,1.2)*0.7
sl,_=light(ringH,k=0.8)
mt=0.5+(sl-0.5)*1.05+(brushed-0.3)*0.1+ (blur(paint,1.5)-0.4)*0.10
ring=ramp(mt,[(0,hexc('#2a1a08')),(0.25,hexc('#6e4a15')),(0.5,hexc('#b98a32')),(0.72,hexc('#e8c46c')),(0.9,hexc('#fff0b8')),(1,(1,1,1))])
ringm=np.clip(Ro+1-rr,0,1)*np.clip(rr-Ri+1,0,1)
img=img*(1-ringm[...,None])+ring*ringm[...,None]
# dark seat between ring and gem
seat=np.clip(Ri+1-rr,0,1)*np.clip(rr-(Ri-16),0,1)
img=img*(1-seat[...,None])+np.array(hexc('#3a2508'))*seat[...,None]*(0.55+0.45*np.clip(1-(rr-(Ri-16))/16,0,1)[...,None]*0+0.0)
# gem
Rg=Ri-14
u=(xx-ox)/Rg; v=(yy-oy)/Rg; q=np.clip(1-u*u-v*v,0,1); z=np.sqrt(q)
gm=np.clip(Rg+1-rr,0,1)
nx,ny,nz=u*0.9,v*0.9,np.sqrt(np.clip(1-(u*0.9)**2-(v*0.9)**2,0,1))
# paint texture perturbation on normal
gy,gx=np.gradient(blur(paint*0.6+fine*0.3,1.2)); nx=nx-gx*1.2; ny=ny-gy*1.2
nl=np.sqrt(nx*nx+ny*ny+nz*nz); nx,ny,nz=nx/nl,ny/nl,nz/nl
L=np.array([-0.45,-0.6,0.66]); L/=np.linalg.norm(L)
dif=np.clip(nx*L[0]+ny*L[1]+nz*L[2],0,1)
body=ramp(0.15+0.85*dif**0.9,[(0,hexc('#04302f')),(0.35,hexc('#0f6d68')),(0.65,hexc('#2fbfae')),(0.9,hexc('#7ff0d8')),(1,hexc('#d6fff4'))])
# depth: darker at rim (fresnel), glow near bottom-right (transmitted light)
fres=np.clip(1-z,0,1)**1.6
body*= (1-0.55*fres)[...,None]
glow=np.exp(-(((u-0.30)**2+(v-0.38)**2)/0.10))
body+= (np.array(hexc('#5ff5dc'))*0.38*glow[...,None])
# inner paint-stroke swirl visible inside the gem
sw=blur(paint,2)
body*= (0.88+0.24*sw)[...,None]
# specular highlights
hx=u+0.38; hy=v+0.42
spec1=np.exp(-((hx/0.34)**2+(hy/0.17)**2))
# rotate highlight by 40deg
a=np.deg2rad(-35); rx=(u+0.34)*np.cos(a)-(v+0.40)*np.sin(a); ry=(u+0.34)*np.sin(a)+(v+0.40)*np.cos(a)
spec1=np.exp(-((rx/0.30)**2+(ry/0.13)**2)*1.4)*z
spec2=np.exp(-(((u-0.35)**2+(v-0.50)**2)/0.012))*0.6
body+= (spec1*0.95+spec2)[...,None]*np.array([1,1,1])
rimline=np.clip(1-np.abs(rr-(Rg-3))/3,0,1)*0.25
body*=(1-rimline)[...,None]
body=np.clip(body,0,1)
img=img*(1-gm[...,None])+body*gm[...,None]
# subtle global film grain
img=np.clip(img+rng.normal(0,0.008,img.shape),0,1)
out=(img*255).astype(np.uint8)
# rounded alpha
alpha=(np.clip(d+0.5,0,1)*255).astype(np.uint8)
rgba=np.dstack([out,alpha]); 
Image.fromarray(rgba,'RGBA').save('/tmp/w/logo_1024.png')
Image.fromarray(rgba,'RGBA').resize((512,512),Image.LANCZOS).save('/tmp/w/logo_512.png')
Image.fromarray(rgba,'RGBA').resize((128,128),Image.LANCZOS).save('/tmp/w/logo_128.png')
