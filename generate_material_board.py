from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
root=Path(r'D:\shift-pixel'); out=root/'prototype'/'data'/'material_direction_board.jpg'
W,H=1600,1000
im=Image.new('RGB',(W,H),'#101820');d=ImageDraw.Draw(im)
font_path=r'C:\Windows\Fonts\msyh.ttc'
def font(sz):
    try:return ImageFont.truetype(font_path,sz)
    except:return ImageFont.load_default()
d.text((60,40),'SHIFT / MATERIAL & LIGHTING DIRECTION',font=font(42),fill='#d8ded7')
d.text((62,100),'Review target — no MHT image has been used as a texture; candidate references await your selection.',font=font(20),fill='#9eacad')
# swatches represent authored PBR direction, not source art
swatches=[('Basalt / sealed concrete','#39444a','Roughness 0.92 · low specular · broad cool shadow'),('Worn steel / institutional hardware','#58686e','Metallic 0.78 · directional highlights · edge wear'),('Enamel signal / stale mint','#6c9b91','Emission 0.78 · only status beacons and access marks'),('Archive cloth / paper','#77798a','Roughness 0.62 · muted lavender separation'),('Pressure isolation / oxblood','#4d3f48','Dark burgundy, restrained; no theatrical gore'),('Food / ration ceramic','#a88a5d','Low saturation ochre · readable stock blocks')]
margin=60; gap=18; cardw=(W-2*margin-gap*2)//3; cardh=220
for i,(title,color,desc) in enumerate(swatches):
    x=margin+(i%3)*(cardw+gap); y=170+(i//3)*(cardh+gap)
    d.rounded_rectangle((x,y,x+cardw,y+cardh),radius=12,fill='#1a252d',outline='#40515a',width=2)
    d.rounded_rectangle((x+18,y+18,x+cardw-18,y+125),radius=7,fill=color)
    # Pixel bevel mockup
    d.rectangle((x+22,y+22,x+cardw-22,y+32),fill='#ffffff22')
    d.rectangle((x+24,y+123,x+cardw-24,y+133),fill='#070b0f')
    d.text((x+20,y+143),title,font=font(22),fill='#e2ddd2')
    d.text((x+20,y+178),desc,font=font(15),fill='#a7b3b5')
# lighting section
y0=654
d.rounded_rectangle((60,y0,1540,935),radius=12,fill='#17232b',outline='#40515a',width=2)
d.text((86,y0+22),'LIGHTING / RENDER TARGET',font=font(24),fill='#d8ded7')
d.text((86,y0+65),'1 warm institutional key · 1 cool low-energy fill · localized beacon pools · restrained volumetric height fog',font=font(18),fill='#bac4c0')
d.text((86,y0+101),'Orthographic 3/4 camera · 0.5-unit voxel module · fine seam/wear shader · soft contact shadows',font=font(18),fill='#bac4c0')
d.text((86,y0+147),'Avoid: toy plastic, glossy candy colors, universal red/green “mental state”, decorative distress without system cause.',font=font(18),fill='#d3a091')
d.text((86,y0+200),'Human sign-off needed for palette, roughness, glare, fog density, silhouette readability, color-vision redundancy.',font=font(18),fill='#9eacad')
im.save(out,quality=92)
print(out)
