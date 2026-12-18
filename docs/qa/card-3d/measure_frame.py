# usage: python measure_frame.py <round_dir>
# Reads rest_{cat,rhino,back}_flat_vs_3d.png (left half flat, right half 3D), compares frame bars
# and corners, and checks paper more than 25 px inside the frame and outside the character.
import sys, os
from PIL import Image, ImageFilter
import numpy as np
L=lambda x:x@[0.299,0.587,0.114]
frame_alpha=Image.open('E:/Cartitas/art_src/3d/split/moldura_3d.png').getchannel('A')
fa=frame_alpha.filter(ImageFilter.MinFilter(9)).resize((512,512),Image.Resampling.BILINEAR)
frame=np.asarray(fa)>250
# Dilate the approved frame alpha by 25 px at 512 so paper samples are safely inside its edge.
frame_512=frame_alpha.resize((512,512),Image.Resampling.BILINEAR)
frame_binary=Image.fromarray((np.asarray(frame_512)>127).astype(np.uint8)*255)
near_frame=np.asarray(frame_binary.filter(ImageFilter.MaxFilter(51)))>0
yy,xx=np.mgrid[0:512,0:512]; c=(np.minimum(xx,511-xx)<95)&(np.minimum(yy,511-yy)<95)
ok=True
for n in ('cat','rhino','duck','back'):
    ca=Image.open('E:/Cartitas/assets/cards/layers/card_%s_char.png'%n).getchannel('A').filter(ImageFilter.MaxFilter(15)).resize((512,512),Image.BILINEAR)
    char_alpha=np.asarray(ca)
    m=frame&(char_alpha<5)
    bg_alpha=Image.open('E:/Cartitas/assets/cards/layers/card_%s_bg.png'%n).getchannel('A').resize((512,512),Image.Resampling.BILINEAR)
    paper=np.asarray(bg_alpha)>250
    paper_mask=paper&~near_frame&(char_alpha<5)
    im=Image.open(os.path.join(sys.argv[1],'rest_%s_flat_vs_3d.png'%n)).convert('RGB'); w,h=im.size
    gap=12 if w>1024 else 0
    card_w=(w-gap)//2
    f=L(np.asarray(im.crop((0,0,card_w,h)).resize((512,512))).astype(float))
    right=card_w+gap
    t=L(np.asarray(im.crop((right,0,right+card_w,h)).resize((512,512))).astype(float))
    row=[]
    for k,mm in (('bars',m&~c),('corners',m&c),('frame',m)):
        a=f[mm].mean(); b=t[mm].mean(); d=100*(b/a-1)
        if k!='frame' and abs(d)>5: ok=False
        row.append('%s %+.1f%% (n=%d)'%(k,d,mm.sum()))
    if paper_mask.sum()==0:
        paper_delta=float('nan')
        ok=False
    else:
        paper_flat=f[paper_mask].mean(); paper_3d=t[paper_mask].mean()
        paper_delta=100*(paper_3d/paper_flat-1)
        if abs(paper_delta)>3: ok=False
    row.append('paper %+.1f%% (n=%d)'%(paper_delta,paper_mask.sum()))
    print(n,' | '.join(row))
print('PASS' if ok else 'FAIL (bars/corners <= 5%, paper <= 3%)')
