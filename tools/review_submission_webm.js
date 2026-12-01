const fs=require('node:fs'),http=require('node:http'),{spawn}=require('node:child_process'),WebSocket=require('ws');
const EDGE='C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',PORT=9471,PROFILE='D:\\shift-pixel\\deliverables\\log_phase2\\video_review_profile';
const URL='http://127.0.0.1:8771/review.html',OUT='D:\\shift-pixel\\deliverables\\提交资料包_实机v3\\review_frames';
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
function json(path){return new Promise((resolve,reject)=>http.get({host:'127.0.0.1',port:PORT,path},r=>{let s='';r.on('data',x=>s+=x);r.on('end',()=>{try{resolve(JSON.parse(s))}catch(e){reject(e)}})}).on('error',reject))}
(async()=>{
 fs.mkdirSync(OUT,{recursive:true});const p=spawn(EDGE,['--headless=new','--no-sandbox','--disable-gpu-sandbox','--enable-unsafe-swiftshader','--use-gl=angle','--use-angle=swiftshader','--user-data-dir='+PROFILE,'--remote-debugging-port='+PORT,'--window-size=1280,900','about:blank'],{stdio:'ignore'});
 let t;for(let i=0;i<80;i++){try{t=await json('/json/list');if(t.length)break}catch{}await sleep(250)}
 if(!t?.length)throw Error('CDP did not start');const page=t.find(x=>x.type==='page')||t[0],ws=new WebSocket(page.webSocketDebuggerUrl,{perMessageDeflate:false});let n=0;const pending=new Map();
 ws.on('message',raw=>{const m=JSON.parse(raw);if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id)}});
 const send=(method,params={})=>new Promise((resolve,reject)=>{const id=++n;const timer=setTimeout(()=>{pending.delete(id);reject(Error('CDP timeout '+method))},30000);pending.set(id,x=>{clearTimeout(timer);resolve(x)});ws.send(JSON.stringify({id,method,params}))});
 await new Promise((resolve,reject)=>{ws.once('open',resolve);ws.once('error',reject)});await send('Runtime.enable');await send('Page.enable');await send('Page.navigate',{url:URL});await sleep(6000);
 async function ev(expression){const x=await send('Runtime.evaluate',{expression,awaitPromise:true,returnByValue:true});if(x.result?.exceptionDetails)throw Error(x.result.exceptionDetails.text);return x.result?.result?.value}
 const duration=await ev('document.querySelector("video").duration');console.log('VIDEO_DURATION='+duration);
 for(const sec of [3,18,35,55,75,95,120,145]){
  if(sec>=duration)continue;
  await ev(`new Promise(resolve=>{const v=document.querySelector("video");const done=()=>{v.removeEventListener("seeked",done);setTimeout(resolve,350)};v.addEventListener("seeked",done);v.currentTime=${sec}})`);
  const shot=await send('Page.captureScreenshot',{format:'png'});fs.writeFileSync(`${OUT}\\frame_${String(sec).padStart(3,'0')}s.png`,Buffer.from(shot.result.data,'base64'));
  console.log('CAPTURED='+sec);
 }
 ws.close();p.kill();setTimeout(()=>process.exit(0),500);
})().catch(e=>{console.error(e.stack);process.exit(1)});
