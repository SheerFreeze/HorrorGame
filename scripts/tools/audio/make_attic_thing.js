// Cuts the sounds of the attic creatures. Run: node make_attic_thing.js <folder with the downloads> <output folder, e.g. assets/audio/attic_thing>
// 189281 is a FLAC (flac_to_wav.js) and 830016 an MP3 (the engine can turn it into a WAV): their names have to go on beginning with the number.
const l=require('./lib.js'),fs=require('fs');const [,,d,out]=process.argv;
const open=(id,f)=>{const w=l.read(d+'/'+fs.readdirSync(d).find(n=>n.startsWith(id+'_')&&n.endsWith('.wav')));const m=w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):Float64Array.from(w.c[0]);return{sr:w.sr,m:l.hp(l.hp(m,w.sr,f),w.sr,f)}};
// from just before it starts, `len` s long, the last `fade` of it fading out
const take=({m,sr},t,len,fade)=>{const c=m.slice(Math.max(0,Math.round((t-.03)*sr)),Math.round((t+len)*sr)),fi=Math.round(.008*sr),fo=Math.round(fade*sr);for(let k=0;k<fi;k++)c[k]*=k/fi;for(let k=0;k<fo;k++)c[c.length-1-k]*=.5-.5*Math.cos(Math.PI*k/fo);return c};
// the loudest `ms` at so many dB, peaks rounded off above -6 dBFS
const level=(c,sr,ms,db)=>{const W=Math.min(c.length,Math.round(ms*sr/1000)),q=l.hp(c,sr,200);let e=0,B=0;for(let k=0;k<c.length;k++){e+=q[k]**2;if(k>=W)e-=q[k-W]**2;B=Math.max(B,e)}const g=10**(db/20)/Math.sqrt(B/W);return c.map(v=>{v*=g;const a=Math.abs(v);return a>.5?Math.sign(v)*(.5+.39*Math.tanh((a-.5)/.39)):v})};
const save=(name,list,sr)=>{fs.mkdirSync(out+'/'+name,{recursive:true});list.forEach((x,i)=>l.write(`${out}/${name}/${name}_${String(i+1).padStart(2,'0')}.wav`,[x],sr));console.log(name,list.map(x=>(x.length/sr).toFixed(2)+'s '+(20*Math.log10(x.reduce((p,v)=>Math.max(p,Math.abs(v)),0))).toFixed(0)).join(' | '))};
{const a=open('273377',70);save('shuffle',[2.66,4.56,5.51,7.09,8.15,9.32,11.01,12.28,12.91,14.59,16.61,22.73,24.25,26.75].map(t=>level(take(a,t,.5,.25),a.sr,80,-18)),a.sr)}
{const a=open('541081',100);save('joints',[.67,1.66,4.16,5.36,6.3].map(t=>level(take(a,t,.42,.2),a.sr,15,-14)),a.sr)}
{const a=open('633193',90);save('cry',[.45,2.33,4.85,7.33].map(t=>level(take(a,t,.85,.4),a.sr,200,-15)),a.sr)}
{const a=open('830016',90);save('rattle',[1.45,3.1,5.85,8.6,12.7].map(t=>level(take(a,t,.75,.25),a.sr,80,-17)),a.sr);save('death',[15.3,23.9].map(t=>level(take(a,t,3.4,1.8),a.sr,300,-16)),a.sr)}
// the breath as a loop: its last 0.4 s lies over what comes before its beginning
{const{m,sr}=open('189281',120);const A=Math.round(25.2*sr),N=Math.round(9*sr),X=Math.round(.4*sr);const c=m.slice(A,A+N);for(let k=0;k<X;k++){const f=k/X;c[N-X+k]=c[N-X+k]*Math.cos(f*Math.PI/2)+m[A-X+k]*Math.sin(f*Math.PI/2)}save('breath',[level(c,sr,400,-20)],sr)}
