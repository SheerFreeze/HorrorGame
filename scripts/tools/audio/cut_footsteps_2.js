// Cuts the second set of footsteps into single takes, levelled like the first set (loudest 80 ms at -18 dB K-weighted).
// Run: node cut_footsteps_2.js <folder with the downloads> <output folder, e.g. assets/audio/footsteps>
// The concrete one is a FLAC: turn it into a WAV first with flac_to_wav.js, its name still beginning with 465299_
const l=require('./lib.js'),fs=require('fs');const [,,d,out]=process.argv;
const bq=(x,b0,b1,b2,a1,a2)=>{let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=b0*v+b1*x1+b2*x2-a1*y1-a2*y2;x2=x1;x1=v;y2=y1;y1=y;return y})};
const hs=(x,sr,f0,g)=>{const A=10**(g/40),w=2*Math.PI*f0/sr,c=Math.cos(w),q=2*Math.sqrt(A)*Math.sin(w)/2*Math.SQRT2,a0=(A+1)-(A-1)*c+q;return bq(x,A*((A+1)+(A-1)*c+q)/a0,-2*A*((A-1)+(A+1)*c)/a0,A*((A+1)+(A-1)*c-q)/a0,2*((A-1)-(A+1)*c)/a0,((A+1)-(A-1)*c-q)/a0)};
const lp=(x,sr,f)=>{for(const Q of [.541,1.307]){const w=2*Math.PI*f/sr,c=Math.cos(w),a=Math.sin(w)/2/Q,a0=1+a;x=bq(x,(1-c)/2/a0,(1-c)/a0,(1-c)/2/a0,-2*c/a0,(1-a)/a0)}return x};
// name, Freesound number, longest take s, where each step begins s
const J=[
['boots_wood','735343',.36,[3.15,4.60,5.77,6.95,10.23,10.84,11.44,12.68,14.70,16.49,17.21,18.49,19.08]],
['boots_wood_run','735343',.32,[24.52,25.18,26.17,26.56,27.51,28.71,29.45,30.19,30.58,31.00,31.33,34.28,35.80]],
['old_wood','210572',.42,[.73,1.26,1.88,2.41,3.28,6.02,7.36,8.76,10.10,11.54,13.05,14.46]],
['old_wood','878285',.42,[2.63,7.10,13.27,15.35,18.29]],
['concrete','465299',.34,[1.68,5.05,5.90,9.21,12.83,15.92,26.13,28.67,29.54,42.25,45.98,50.68,53.26,54.95]],
['damp','770085',.46,[.48,1.57,2.68,3.18,3.75,4.30,4.86,5.40,5.95,6.49]],
['damp_run','770085',.36,[15.59,16.03,16.47,17.28,17.70,18.08,18.88,19.73,20.46,20.85,21.25,22.22]],
['mud','770097',.55,[2.81,5.35,6.04,6.85,8.94,9.91,10.88,12.59,14.09]],
['mud_run','770097',.40,[17.96,18.58,19.45,19.91,20.74,21.19,21.89,22.31,22.77,24.83,25.66,28.75]],
['hard_gravel','556002',.60,[.49,1.60,2.58,3.70,4.77,5.90,7.02,8.15,9.29,10.49,11.56]],
['hard_gravel_run','556002',.38,[13.67,14.10,14.53,14.93,15.35,15.76,16.17,16.59,17.00,17.43]],
['hard_gravel_land','556002',.50,[19.45,21.01,22.52,24.28,25.88]]];
const done={};
for(const [name,id,longest,T] of J){const w=l.read(d+'/'+fs.readdirSync(d).find(f=>f.startsWith(id+'_')&&f.endsWith('.wav')));let sr=w.sr,m=w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):Float64Array.from(w.c[0]);
 if(sr==96000){m=lp(lp(m,sr,20000),sr,21000).filter((_,i)=>i%2==0);sr=48000}m=l.hp(m,sr,55);const dir=out+'/'+name;fs.mkdirSync(dir,{recursive:true});const kept=done[name]??=[];const info=[];
 for(const t of T){let c=m.slice(Math.round((t-.02)*sr),Math.round((t+longest)*sr));const p0=c.reduce((q,v)=>Math.max(q,Math.abs(v)),0);
  const s=c.findIndex(v=>Math.abs(v)>p0*.04);c=c.slice(Math.max(0,s-Math.round(.004*sr)));
  // the file repeats itself in places: the same step twice is left out
  const n=Math.round(.08*sr),near=(x,y)=>{let best=0;for(let g=-240;g<=240;g+=2){let a=0,b=0,ab=0;for(let i=240;i<n;i++){const u=x[i],v=y[i+g];a+=u*u;b+=v*v;ab+=u*v}best=Math.max(best,Math.abs(ab)/Math.sqrt(a*b+1e-20))}return best};
  if(kept.some(k=>near(c,k.raw)>.9)){info.push(t+' SAME');continue}const raw=c.slice();
  const fi=Math.round(.002*sr),fo=Math.round(Math.min(.12,c.length/sr*.35)*sr);for(let k=0;k<fi;k++)c[k]*=k/fi;for(let k=0;k<fo;k++)c[c.length-1-k]*=.5-.5*Math.cos(Math.PI*k/fo);
  const W=Math.round(.08*sr),q=l.hp(hs(c,sr,1682,4),sr,38);let e=0,B=0;for(let k=0;k<c.length;k++){e+=q[k]**2;if(k>=W)e-=q[k-W]**2;B=Math.max(B,e)}const g=10**(-18/20)/Math.sqrt(B/W);let pk=0;
  c=c.map(v=>{v*=g;const a=Math.abs(v);pk=Math.max(pk,a);return a>.5?Math.sign(v)*(.5+.39*Math.tanh((a-.5)/.39)):v});kept.push({raw});
  l.write(`${dir}/${name}_${String(kept.length).padStart(2,'0')}.wav`,[c],sr);info.push(`${t} g${(20*Math.log10(g)).toFixed(0)} pk${(20*Math.log10(pk)).toFixed(0)}`)}
 console.log(name,kept.length,'takes:',info.join(' | '))}
