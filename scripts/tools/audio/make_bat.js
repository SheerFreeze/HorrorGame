// Cuts and layers the sounds of the bat. Run: node make_bat.js <folder with the downloads> <output folder, e.g. assets/audio/bat>
// 879841 is an MP3: turn it into a WAV first (the engine can do it), its name still beginning with 879841_
const l=require('./lib.js'),fs=require('fs');const [,,d,out]=process.argv;
const lp=(x,sr,f)=>{const w=2*Math.PI*f/sr,c=Math.cos(w),a=Math.sin(w)/1.414,a0=1+a,b=(1-c)/2/a0;let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=b*v+2*b*x1+b*x2+2*c/a0*y1-(1-a)/a0*y2;x2=x1;x1=v;y2=y1;y1=y;return y})};
const open=id=>{const f=fs.readdirSync(d).find(f=>f.startsWith(id+'_')&&f.endsWith('.wav'));if(!f)return null;const w=l.read(d+'/'+f);return{sr:w.sr,m:w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):Float64Array.from(w.c[0])}};
const peak=x=>x.reduce((q,v)=>Math.max(q,Math.abs(v)),0);
// one take: from just before its first 5 % of peak, `len` s long, faded out over the last 40 %
const take=(m,sr,t,len)=>{const c=m.slice(Math.round((t-.03)*sr),Math.round((t+len)*sr)),p=peak(c.subarray(0,Math.round(.2*sr))),s=c.findIndex(v=>Math.abs(v)>p*.05),r=c.slice(Math.max(0,s-Math.round(.002*sr)));const fo=Math.round(r.length*.4);for(let k=0;k<fo;k++)r[r.length-1-k]*=.5-.5*Math.cos(Math.PI*k/fo);for(let k=0;k<48;k++)r[k]*=k/48;return r};
// slower and lower by so many semitones (a negative number)
const lower=(x,st)=>{const q=2**(st/12),n=Math.floor((x.length-2)/q);return Float64Array.from({length:n},(_,i)=>{const p=i*q,k=p|0,f=p-k;return x[k]*(1-f)+x[k+1]*f})};
const save=(name,list,sr,db)=>{fs.mkdirSync(out+'/'+name,{recursive:true});list.forEach((x,i)=>{const g=10**(db/20)/peak(x);l.write(`${out}/${name}/${name}_${String(i+1).padStart(2,'0')}.wav`,[x.map(v=>v*g)],sr)});console.log(name,list.length,'takes, longest',Math.max(...list.map(x=>x.length/sr)).toFixed(2),'s, low to high',JSON.stringify(l.bands(Float64Array.from({length:40000},(_,i)=>list[0][i]||0),sr).map(v=>v)))};
// into a body: the stick on leather (high-passed at 300 Hz, the ball booms), the full weight of a kick below 250 Hz 10 dB under it,
// the kick's own smack above 300 Hz, and 7 dB under it the knock of the wood, dulled at 2.5 kHz
{const a=open('569541'),b=open('586841'),w=open('319213');const cr=l.hp(l.hp(a.m,a.sr,300),a.sr,300),ki=lp(lp(l.hp(b.m,b.sr,60),b.sr,250),b.sr,250),sm=l.hp(l.hp(b.m,b.sr,300),b.sr,300),kn=lp(l.hp(w.m,w.sr,150),w.sr,2500);const K=[.55,2.57,4.57,6.57,8.54,10.59,12.56],W=[4.11,8.32,11.5,14.91,21.63,22.27];
 save('body',[.72,1.82,3.09,4.86,6.14,8.39,9.76,11.63,13.28,14.47,16.28,18.42].map((t,i)=>{const P=[[take(cr,a.sr,t,.35),1],[take(ki,b.sr,K[i%7],.28),.33],[take(sm,b.sr,K[(i+3)%7],.25),.8],[lower(take(kn,w.sr,W[i%6],.18),-4),.45]];const o=new Float64Array(Math.max(...P.map(p=>p[0].length)));for(const[x,g]of P){const h=g/peak(x);x.forEach((v,j)=>o[j]+=v*h)}return o.map(v=>Math.tanh(1.1*v))}),a.sr,-2)}
// into a wall or furniture: a dry knock, 3 semitones down
{const a=open('319213'),m=l.hp(a.m,a.sr,120);save('knock',[4.11,5.29,8.32,10.42,11.5,12.5,14.91,15.83,21.63,22.27,23.66,24.43].map(t=>lower(take(m,a.sr,t,.2),-3)),a.sr,-3)}
// hands on the bat: the quieter ones for the wind-up, the others for picking it up
{const a=open('879841'),m=l.hp(a.m,a.sr,100);save('grip',[8.34,9.68,12.02,13.39].map(t=>take(m,a.sr,t,.28)),a.sr,-6);save('pickup',[.51,2.09,5.1,6.86,14.68,16.96].map(t=>take(m,a.sr,t,.32)),a.sr,-6)}
// the swing: 0.35 s around the loudest moment, 2.5 semitones down, that moment 0.14 s in
{const a=open('181906');if(!a)console.log('swing: 181906 is not there');else{const m=l.hp(l.hp(a.m,a.sr,150),a.sr,150),list=[];for(const t of [.2,1.9,3.6,5.1,6.5,8,9.3,10.8]){const from=Math.round((t-.15)*a.sr),w=m.slice(Math.max(0,from),Math.round((t+.25)*a.sr));const e=lp(w.map(Math.abs),a.sr,30);let at=0;e.forEach((v,i)=>{if(v>e[at])at=i});const q=2**(2.5/12),s=Math.max(0,at-Math.round(.14*a.sr/q)),x=lower(w.slice(s,s+Math.round(.35*a.sr/q)),-2.5);const fi=Math.round(.03*a.sr),fo=Math.round(.12*a.sr);for(let k=0;k<fi;k++)x[k]*=k/fi;for(let k=0;k<fo;k++)x[x.length-1-k]*=.5-.5*Math.cos(Math.PI*k/fo);list.push(x)}save('swing',list,a.sr,-4)}}
