// Cuts door, lock, floorboard, flashlight and switch recordings into single takes, and levels them.
// Run: node cut_takes.js <folder with the downloads> <output folder> [only names that start with this, e.g. switches/]
const l=require('./lib.js'),fs=require('fs');const [,,d,out,only]=process.argv;
const bq=(x,b0,b1,b2,a1,a2)=>{let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=b0*v+b1*x1+b2*x2-a1*y1-a2*y2;x2=x1;x1=v;y2=y1;y1=y;return y})};
const hs=(x,sr,f0,g)=>{const A=10**(g/40),w=2*Math.PI*f0/sr,c=Math.cos(w),q=2*Math.sqrt(A)*Math.sin(w)/2*Math.SQRT2,a0=(A+1)-(A-1)*c+q;return bq(x,A*((A+1)+(A-1)*c+q)/a0,-2*A*((A-1)+(A+1)*c)/a0,A*((A+1)+(A-1)*c-q)/a0,2*((A-1)-(A+1)*c)/a0,((A+1)-(A-1)*c-q)/a0)};
// low shelf = gain times the opposite high shelf
const ls=(x,sr,f0,g)=>hs(x,sr,f0,-g).map(v=>v*10**(g/20));
const lp=(x,sr,f)=>{for(const Q of [.541,1.307]){const w=2*Math.PI*f/sr,c=Math.cos(w),a=Math.sin(w)/2/Q,a0=1+a;x=bq(x,(1-c)/2/a0,(1-c)/a0,(1-c)/2/a0,-2*c/a0,(1-a)/a0)}return x};
const kw=(x,sr)=>l.hp(hs(x,sr,1682,4),sr,38);
const LP=f=>(x,s)=>lp(x,s,f);
// One line per sound: folder/name, Freesound number, high-pass Hz, [start, end] of each take in seconds,
// loudness window ms, EQ or null, fade out ms,
// and the loudness each take gets in its loudest window (-18 dB K-weighted if left out; lower where sharp cracks would distort).
const J=[
['doors/creak','345311',250,[[1.30,1.88],[2.24,2.70],[5.30,6.00],[6.40,7.72],[9.20,9.56],[11.80,12.72],[15.26,15.52],[29.44,30.90]],300,(x,s)=>hs(x,s,4000,-4),60],
['doors/knob','218324',80,[[.24,.56],[4.0,4.32],[5.76,6.08],[8.19,8.48],[9.73,10.03],[12.68,12.90],[13.31,13.56]],80,null,60],
['doors/close_interior','505957',60,[[6.70,7.22],[10.42,10.98],[15.17,15.80],[18.69,19.16]],80,(x,s)=>ls(x,s,200,-6),120],
['doors/close_exterior','505957',60,[[6.70,7.22],[10.42,10.98],[15.17,15.80],[18.69,19.16]],80,null,120],
['doors/locked','768656',80,[[.03,.62],[1.39,2.20],[2.98,3.80],[4.40,5.06],[5.69,6.45],[7.02,7.72],[8.33,9.22],[9.87,10.68]],80,null,60],
['doors/slow_creak','393801',100,[[0,6.02]],300,(x,s)=>hs(x,s,5000,-3),40],
['doors/lock_turn','184308',120,[[.98,1.75]],80,null,150],
['doors/unlock_turn','184308',120,[[3.72,4.35]],80,null,120],
['doors/soft_latch','505957',60,[[6.70,7.22],[10.42,10.98],[15.17,15.80],[18.69,19.16]],80,(x,s)=>lp(ls(x,s,200,-6),s,4000),120],
['opening/floorboard','119837',100,[[.12,.95]],80,LP(2500),80],
['flashlight/button','652995',150,[[0,.2],[.96,1.16],[2.15,2.32],[3.24,3.40]],20,null,40],
['flashlight/battery_in','472477',150,[[0,.42]],80,null,300],
['switches/wall_on','830499',150,[[.58,.68],[2.98,3.08],[5.92,6.02],[9.24,9.34]],20,null,30],
['switches/wall_off','830499',150,[[1.47,1.57],[4.42,4.52],[7.44,7.54],[11.27,11.37]],20,null,30],
['switches/lamp_on','66793',150,[[.24,.42],[3.24,3.50],[5.09,5.52]],20,null,60],
['switches/lamp_off','66793',150,[[2.10,2.28],[4.04,4.20],[7.24,7.66]],20,null,60],
['pistol/shot','402789',60,[[1.25,1.82]],80,null,150],
['pistol/dry','171211',150,[[1.27,1.40]],20,null,40],
['pistol/clip_out','674743',120,[[0,.30],[4.44,4.74],[9.58,9.93]],80,null,60],
['pistol/clip_in','674743',120,[[2.08,2.82],[6.32,7.02],[11.40,12.06]],80,null,80],
['pistol/round','431830',150,[[6.52,6.70],[6.76,6.92],[6.94,7.07],[7.88,8.13],[8.89,8.98],[10.38,10.70]],20,null,30],
['pistol/hit_flesh','423301',80,[[.10,.27],[.50,.63],[.86,1.0],[1.20,1.36],[1.52,1.72]],80,null,40],
['phone/ring','556499',150,[[0,5.72]],300,null,30],
['latch/wire','570188',300,[[3.27,3.43],[5.90,5.99],[17.59,17.76],[19.00,19.13]],20,null,30],
['latch/slip','570188',300,[[9.56,9.80],[13.37,13.75],[23.39,23.85],[26.36,26.70]],40,null,60],
['latch/caught','583240',200,[[.03,.26],[1.65,1.81],[1.94,2.08],[3.69,4.12]],20,null,40],
['latch/dropped','455806',120,[[1.06,1.38],[2.08,2.42],[3.42,3.86]],40,null,80],
['latch/yank','743258',200,[[0,.162]],40,null,30],
['latch/clack','583240',120,[[8.83,9.10]],40,null,80],
['closet/rail','197892',200,[[1.96,2.58],[9.59,10.21]],80,null,120],
['closet/rail_slide','878152',200,[[0,.90]],80,null,200],
['closet/clothes','641382',120,[[3.29,3.58],[3.84,4.24]],80,null,100],
['closet/lid','583718',120,[[0,.319]],40,null,60],
['closet/blanket','83235',100,[[.36,.95]],80,null,150],
['tape/button','624637',100,[[.07,.56],[9.03,9.52],[13.43,13.92]],40,null,80],
['tape/stop','624637',100,[[2.41,2.53],[4.32,4.50],[10.96,11.15]],20,null,50],
['tape/click','624637',200,[[2.73,2.81],[4.69,4.89]],20,null,30],
['arrival/drive','784175',40,[[0.02,11.98]],400,null,300],
['arrival/engine_off','187075',40,[[22.3,27.5]],400,null,300],
['arrival/car_door','574245',60,[[.22,.62],[1.86,2.40]],80,null,120],
['arrival/keys_hook','559246',200,[[.04,1.45]],60,null,250],
['arrival/bag_down','438988',50,[[1.05,1.55]],80,null,200],
['arrival/sheets','573724',120,[[.95,3.3]],200,null,300],
['arrival/sigh','389998',100,[[.28,4.85]],200,null,300],
['journal/pencil','556400',300,[[.30,1.05],[3.70,4.55],[6.25,7.45],[15.15,16.40]],60,null,80],
['opening/sit_up','573730',120,[[1.05,2.85]],200,null,250],
['key_box/dial','708579',400,[[.82,.94],[1.29,1.41],[2.27,2.39],[3.50,3.62],[4.57,4.69]],20,null,40],
['key_box/latch','824996',300,[[.23,.32]],20,null,40],
['key_box/door','824996',150,[[1.24,1.60]],60,null,120],
['key_box/door_b','828778',200,[[.16,.74]],60,null,150],
['key_box/rattle','164670',200,[[.65,1.22],[1.22,1.94]],60,null,120],
['key_box/rattle_b','778062',200,[[.67,1.20]],60,null,150],
['pickup/keys','267711',200,[[1.01,1.32]],40,null,60],
['pickup/keys_b','248037',200,[[.41,.77]],40,null,60],
['pickup/paper','509878',200,[[.12,.36],[.79,.98]],40,null,50],
['pickup/paper_b','496460',200,[[.96,1.36]],40,null,60],
['pickup/paper_c','496468',200,[[.39,.67]],40,null,60],
['pickup/bag','496461',120,[[.69,1.25],[1.45,2.20]],80,null,120],
['pickup/gun','19289',100,[[.18,.72],[2.61,3.03],[4.60,5.07],[7.61,8.42]],80,null,100],
['phone/pick_up','559475',100,[[.05,.20],[.98,1.31],[1.97,2.26],[2.90,3.25]],80,null,60],
['phone/hang_up','559475',100,[[4.39,4.64],[5.23,5.47],[6.12,6.48],[7.06,7.42]],80,null,60],
['clock/tick','797574',80,[[23.77,24.15]],80,null,60],
['clock/tock','797574',60,[[22.72,23.14]],80,null,60],
['clock/stop','797574',60,[[79.36,79.95]],80,null,120],
['ambience/house_creaks/floor','638410',90,[[8.64,9.10],[14.94,16.10],[18.40,18.90],[28.42,28.96],[29.78,30.16],[75.00,76.00],[83.06,83.80],[85.07,85.50]],300,null,80,-26],
['ambience/house_creaks/timber','140047',90,[[141.8,143.4],[144.15,145.4],[146.55,148.2],[224.5,225.6],[233.85,235.1]],300,null,300,-25],
['ambience/woods/tree','140047',70,[[9.35,11.6],[12.7,14.3],[19.0,20.3],[20.4,22.0],[29.25,30.8],[51.5,53.1],[88.3,89.9],[229.3,230.9]],300,null,400,-26],
['ambience/woods/branch','434555',100,[[10.45,10.95],[25.88,26.45],[31.10,31.60],[35.08,35.45],[45.65,46.00],[48.13,48.50]],80,LP(7000),150,-27],
['ambience/woods/fox','832436',250,[[3.60,5.40],[9.40,11.0],[24.0,25.7],[30.35,32.1],[57.0,58.4],[63.5,65.0]],300,null,500]];
for(const[n,id,hp,T,W0,eq,fo0,level=-18]of J){if(only&&!n.startsWith(only))continue;const w=l.read(d+'/'+fs.readdirSync(d).find(f=>f.startsWith(id+'_')));let sr=w.sr,m=w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):w.c[0];
 if(sr==96000){m=lp(lp(m,sr,20000),sr,21000).filter((_,i)=>i%2==0);sr=48000}
 m=l.hp(m,sr,hp);if(eq)m=eq(m,sr);const dir=out+'/'+n;fs.mkdirSync(dir,{recursive:true});const o=[];let all=[];
 T.forEach(([a,b],i)=>{let c=m.slice(Math.round(a*sr),Math.round(b*sr));
  // start 4 ms before the sound passes -30 dB of its peak
  const p0=c.reduce((q,v)=>Math.max(q,Math.abs(v)),0);let s=c.findIndex(v=>Math.abs(v)>p0*.0316);c=c.slice(Math.max(0,s-Math.round(.004*sr)));
  const fi=Math.round(.003*sr),fo=Math.round(fo0/1000*sr);for(let k=0;k<fi;k++)c[k]*=k/fi;for(let k=0;k<fo;k++)c[c.length-1-k]*=.5-.5*Math.cos(Math.PI*k/fo);
  const W=Math.min(c.length,Math.round(W0/1000*sr)),q=kw(c,sr);let e=0,B=0;for(let k=0;k<c.length;k++){e+=q[k]**2;if(k>=W)e-=q[k-W]**2;B=Math.max(B,e)}const g=10**(level/20)/Math.sqrt(B/W);let pk=0,pk2=0;
  c=c.map(v=>{v*=g;const q=Math.abs(v);pk=Math.max(pk,q);if(q>.5)v=Math.sign(v)*(.5+.39*Math.tanh((q-.5)/.39));pk2=Math.max(pk2,Math.abs(v));return v});
  l.write(`${dir}/${n.split('/').pop()}_${String(i+1).padStart(2,'0')}.wav`,[c],sr);for(const v of c)all.push(v);o.push(`${(c.length/sr*1000).toFixed(0)}ms g${(20*Math.log10(g)).toFixed(0)} pk${(20*Math.log10(pk)).toFixed(0)}>${(20*Math.log10(pk2)).toFixed(1)}`)});
 const x=new Float64Array(Math.max(all.length,32768));x.set(all);console.log(n,o.join(' | '),'\n   bands',l.bands(x,sr).join(' | '))}
