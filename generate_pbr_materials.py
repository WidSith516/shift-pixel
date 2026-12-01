from pathlib import Path
import json
import numpy as np
from PIL import Image

ROOT=Path(r'D:\shift-pixel\prototype')
OUT=ROOT/'art'/'materials'
OUT.mkdir(parents=True,exist_ok=True)
# Authored/synthetic materials: no MHT images, external photos, or downloaded textures.
SPECS={
 'concrete':{'base':[112,118,116],'rough':0.91,'metal':0.,'grain':10.,'kind':'stone'},
 'plaster':{'base':[166,169,155],'rough':0.86,'metal':0.,'grain':5.,'kind':'paint'},
 'linoleum':{'base':[76,93,89],'rough':0.65,'metal':0.,'grain':5.,'kind':'floor'},
 'steel':{'base':[129,142,146],'rough':0.38,'metal':0.90,'grain':5.,'kind':'brushed'},
 'painted_steel':{'base':[101,121,120],'rough':0.56,'metal':0.15,'grain':4.,'kind':'paint'},
 'cloth':{'base':[130,137,130],'rough':0.96,'metal':0.,'grain':4.,'kind':'woven'},
 'paper':{'base':[188,175,147],'rough':0.90,'metal':0.,'grain':3.,'kind':'paper'},
 'rubber':{'base':[39,44,46],'rough':0.88,'metal':0.,'grain':3.,'kind':'floor'}
}
N=256
Y,X=np.mgrid[:N,:N]
for i,(name,spec) in enumerate(SPECS.items()):
 rng=np.random.default_rng(98741+i)
 small=rng.random((16,16)).astype(np.float32)
 coarse=np.array(Image.fromarray((small*255).astype(np.uint8)).resize((N,N),Image.Resampling.BILINEAR),dtype=float)/255.
 noise=rng.normal(0,1,(N,N))
 height=coarse*0.035+noise*0.002
 variation=(coarse-.5)*spec['grain']*2+noise*spec['grain']*.22
 if spec['kind']=='brushed':
  lines=rng.normal(0,1,(N,1))
  variation+=lines*4
  height+=np.repeat(lines,N,axis=1)*.008
 elif spec['kind']=='woven':
  weave=(np.sin(X*np.pi)*0.5+np.cos(Y*np.pi*.5)*.5)
  variation+=weave*4
  height+=weave*.009
 elif spec['kind']=='stone':
  pores=rng.random((N,N))>.993
  variation[pores]-=25
  height[pores]-=.05
 elif spec['kind']=='floor':
  # Fine seams in a tiling surface, not repeated checkerboard cubes.
  seam=(X<2)|(Y<2)
  variation[seam]-=11
  height[seam]-=.012
 elif spec['kind']=='paper':
  variation+=(np.sin(Y*.18)+np.sin(X*.8))*0.6
 base=np.array(spec['base'],dtype=float)[None,None,:]
 albedo=np.clip(base+variation[:,:,None],0,255).astype(np.uint8)
 rough=np.clip(spec['rough']+(coarse-.5)*.10,0.05,1)
 ao=np.clip(1-(height.max()-height)*.8,.78,1)
 orm=np.stack([ao,rough,np.full_like(rough,spec['metal'])],axis=-1)
 dx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*4
 dy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*4
 norm=np.stack([-dx,dy,np.ones_like(dx)],axis=-1)
 norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
 normal=np.clip((norm*.5+.5)*255,0,255).astype(np.uint8)
 Image.fromarray(albedo).save(OUT/f'{name}_albedo.png')
 Image.fromarray((orm*255).astype(np.uint8)).save(OUT/f'{name}_orm.png')
 Image.fromarray(normal).save(OUT/f'{name}_normal.png')
manifest={'version':1,'size':N,'license':'Project-authored deterministic procedural textures; no third-party image inputs.','normal_convention':'Godot tangent-space (+Y), RGB normal','orm_channels':{'R':'occlusion','G':'roughness','B':'metallic'},'materials':SPECS}
(OUT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
print(f'Generated {len(SPECS)*3} PBR maps under {OUT}')
