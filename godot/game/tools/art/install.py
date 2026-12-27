# out/ → the game: rig pictures (lossy webp inside the pck, mipmaps on), rigs.bin, flat portraits
from paths import GAME,WORK,FONTS,ESR
import os,glob,shutil,re,subprocess,sys,cv2,numpy as np
from up import load,save,A
G=GAME
IMP='''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://%s"

[params]

compress/mode=%d
compress/high_quality=false
compress/lossy_quality=%s
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
'''
def put(src_img,rel,mode=1,q=0.9):
    p=G+rel; os.makedirs(os.path.dirname(p),exist_ok=True); save(p,src_img)
    if not os.path.exists(p+'.import'): open(p+'.import','w').write(IMP%(rel,mode,q))
if __name__=='__main__':
    for f in sorted(glob.glob(WORK+'out/*.png')): put(load(f),'assets/rig/'+os.path.basename(f))
    shutil.copy(WORK+'out/rigs.bin',G+'data/rigs.bin')
    subprocess.run(['du','-sh',G+'assets/rig',G+'data/rigs.bin'])
