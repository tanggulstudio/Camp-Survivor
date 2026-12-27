from paths import GAME,WORK,FONTS,ESR
import ncnn, numpy as np, cv2, glob, os, sys, time
from scipy import ndimage as nd
A=GAME+'assets/'
M=ESR+'models/realesrgan-x4plus-anime'
net=ncnn.Net(); net.opt.num_threads=2; net.opt.use_vulkan_compute=False; net.opt.use_winograd_convolution=True; net.opt.lightmode=True
net.load_param(M+'.param'); net.load_model(M+'.bin')
def x4(rgb):
    h,w=rgb.shape[:2]; S=120; o=12
    if h<=S+o and w<=S+o: return x4t(rgb)
    out=np.zeros((h*4,w*4,3),np.uint8)
    for y in range(0,h,S):
        for x in range(0,w,S):
            y0,x0=max(0,y-o),max(0,x-o); y1,x1=min(h,y+S+o),min(w,x+S+o); t=x4t(rgb[y0:y1,x0:x1].copy())
            ye,xe=min(h,y+S),min(w,x+S); out[y*4:ye*4,x*4:xe*4]=t[(y-y0)*4:(ye-y0)*4,(x-x0)*4:(xe-x0)*4]
    return out
def x4t(rgb):                      # uint8 HxWx3 RGB
    h,w=rgb.shape[:2]; p=10
    im=cv2.copyMakeBorder(rgb,p,p,p,p,cv2.BORDER_REFLECT_101)
    m=ncnn.Mat.from_pixels(im.copy(),ncnn.Mat.PixelType.PIXEL_RGB,im.shape[1],im.shape[0])
    m.substract_mean_normalize([0,0,0],[1/255.]*3)
    ex=net.create_extractor(); ex.input('data',m); r,o=ex.extract('output')
    o=np.array(o).transpose(1,2,0)
    o=np.clip(o*255+.5,0,255).astype(np.uint8)
    return o[p*4:(p+h)*4,p*4:(p+w)*4]
def bleed(rgba):                  # colour of the nearest opaque pixel under transparent ones
    a=rgba[...,3]; solid=a>40
    if not solid.any(): return rgba[...,:3].copy()
    idx=nd.distance_transform_edt(~solid,return_distances=False,return_indices=True)
    return rgba[...,:3][idx[0],idx[1]]
def up2(rgba,k=2.0):
    h,w=rgba.shape[:2]
    c=x4(bleed(rgba)); a=x4(np.repeat(rgba[...,3:4],3,2))[...,1]
    size=(int(round(w*k)),int(round(h*k)))
    c=cv2.resize(c,size,interpolation=cv2.INTER_AREA); a=cv2.resize(a,size,interpolation=cv2.INTER_AREA)
    a=np.clip((a.astype(np.float32)-6)*255/243,0,255).astype(np.uint8)
    return np.dstack([c,a])
def load(p): return cv2.cvtColor(cv2.imread(p,cv2.IMREAD_UNCHANGED),cv2.COLOR_BGRA2RGBA) if cv2.imread(p,cv2.IMREAD_UNCHANGED).shape[2]==4 else np.dstack([cv2.cvtColor(cv2.imread(p),cv2.COLOR_BGR2RGB),np.full(cv2.imread(p).shape[:2],255,np.uint8)])
def save(p,rgba): cv2.imwrite(p,cv2.cvtColor(rgba,cv2.COLOR_RGBA2BGRA))
