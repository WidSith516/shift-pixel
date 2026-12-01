from pathlib import Path
import re
p=Path(r'D:\shift-pixel\deliverables\SHIFT_第二阶段UI_离线交互原型.html')
s=p.read_text(encoding='utf-8')
s=s.replace('position:relative;min-width:800px;height:500px;','position:relative;min-width:1000px;height:560px;')
s=s.replace('position:absolute;width:145px;min-height:67px;','position:absolute;width:125px;min-height:70px;')
s=s.replace('.room:hover{transform:translateY(-2px);border-color:var(--leaf)}','.room:hover{transform:translateY(-2px);border-color:var(--leaf)}.room.vestibule{width:95px;min-height:46px;padding:5px 7px;background:#17262d;border-color:#7d8770}.room.vestibule .name{font-size:10px}.room.vestibule .sub{font-size:9px}')
s=s.replace('width:18%;height:27%;','width:18%;height:24%;')
s=s.replace('class="room ${priv?', 'class="room ${kind.startsWith(\'vestibule\')?\'vestibule\':\'\'} ${priv?')
start=s.index('function floorMap(){')
end=s.index('\nfunction sidebar(){',start)
new='''function floorMap(){
 if(state.floor===1){
  return `<div class="map-scroll"><div class="map"><svg viewBox="0 0 1000 560" preserveAspectRatio="none" aria-hidden="true"><path class="route-main" d="M83 280 C150 92 317 82 500 82 C683 82 850 92 917 280 C850 464 683 477 500 477 C317 477 150 464 83 280Z"/><path class="route-backup" d="M165 98 C150 215 150 335 165 462 M835 98 C850 215 850 335 835 462 M165 280 C270 233 350 222 420 228 M580 228 C650 222 730 233 835 280 M165 280 C270 328 350 340 420 333 M580 333 C650 340 730 328 835 280"/><path class="route-backup" d="M275 85 L275 145 M725 85 L725 145"/><path class="sightline ${state.overlay==='sight'?'':'hidden'}" d="M500 280 L275 118 M500 280 L725 118 M500 280 L195 247 M500 280 L805 247 M500 280 L195 336 M500 280 L805 336"/><circle cx="500" cy="280" r="110" fill="none" stroke="#6d8276" stroke-width="2" stroke-dasharray="3 8" opacity=".5"/></svg>
   <div class="zone-center"><b>公共中庭 / 活动厅</b><small>可加入、旁观、退出；路径不强迫穿过活动区。</small></div>
   <div class="stair" style="left:.4%;top:46%">A · 公共楼梯</div><div class="stair" style="right:.4%;top:46%">B · 备用楼梯</div>
   ${room(7,7,'共同用餐 / 厨房','dining','共享餐桌与茶水台',[0,3])}
   ${room(27,7,'访谈室 A','interviewA','预约/用途受限',[],false,true)}
   ${room(62,7,'偏置观察 / 交班台','observer','仅当前协议公共扇区',[],false,true)}
   ${room(82,7,'访谈室 B','interviewB','预约/用途受限',[],false,true)}
   ${room(7,31,'维护与能源','maintenance','噪声缓冲侧',[],false,true)}
   ${room(18,42,'小组客厅 / 退让区','lounge','可加入/旁观/离开',[2,5])}
   ${room(82,31,'轻活动室','movement','舒展/低强度活动',[7])}
   ${room(7,60,'储藏 / 洗衣','storage','后勤服务',[],false,true)}
   ${room(82,60,'授权公开展示','display','仅批准材料/版本',[],false,true)}
   ${room(13,78,'阅读 / 窗边','reading','可独处/旁观',[5])}
   ${room(41,78,'共同制作 / 桌面活动','maker','工具/容量/归还',[2,6])}
   ${room(70,78,'受限档案库','archive','材料用途分区',[],false,true)}
   <div class="scale-label">一层 · 12间主要房（六活动含中庭 + 四制度/来源 + 两后勤）；走廊/楼梯/观察台不计房间。墙体/净空在全楼灰盒里逐Seed验证。</div></div></div>`
 }
 const positions=[[10,7],[26,7],[68,7],[84,7],[10,73],[26,73],[68,73],[84,73]];
 const rooms=names.map((n,i)=>room(positions[i][0],positions[i][1],n+' · 私室','private'+i,'内室不在公共观察图层',[],true)).join('');
 const vestibules=[room(18,33,'前厅 A · 共用门槛','vestibuleA','两人/单门/可协商',[],false,true),room(76,33,'前厅 B · 共用门槛','vestibuleB','两人/单门/可协商',[],false,true),room(18,59,'前厅 C · 共用门槛','vestibuleC','两人/单门/可协商',[],false,true),room(76,59,'前厅 D · 共用门槛','vestibuleD','两人/单门/可协商',[],false,true)].join('');
 const sight=state.overlay==='sight'?'<path d="M170 280 L275 207 M830 280 L725 207 M170 280 L275 352 M830 280 L725 352" class="sightline"/>':'';
 return `<div class="map-scroll"><div class="map" style="height:560px"><svg viewBox="0 0 1000 560" preserveAspectRatio="none"><path class="route-main" d="M85 112 C200 50 800 50 915 112 L915 448 C800 510 200 510 85 448 Z"/><path class="route-backup" d="M85 112 L85 448 M915 112 L915 448 M85 280 C280 220 720 220 915 280"/>${sight}</svg><div class="stair" style="left:.4%;top:46%">A · 连公共层</div><div class="stair" style="right:.4%;top:46%">B · 独立备份</div>${rooms}${vestibules}<div class="scale-label">二层 · 8私室分为4个双人前厅生活单元；橙线只指向共享门槛，不越过私室门。公开路径不经由任何私室。</div></div></div>`;
}'''
s=s[:start]+new+s[end:]
# Floor 1 button copy, initial URL can select a review page without additional packages.
s=s.replace('function render(){tabnav();', 'function render(){tabnav();')
s=s.replace("render();\n</script>","const requestedPage=new URLSearchParams(location.search).get('page');if(pages.some(([id])=>id===requestedPage))state.page=requestedPage;render();\n</script>")
p.write_text(s,encoding='utf-8')
# extract the actual script for node check
blocks=re.findall(r'<script>(.*?)</script>',s,re.S)
assert len(blocks)==1
Path(r'D:\shift-pixel\prototype\ui_mock_v4_check.js').write_text(blocks[0],encoding='utf-8')
print('Revised room placement and two-floor map; embedded script length',len(blocks[0]))
