// Cuts one stroke of the grandfather clock's bell. The recording has ticks, handling clicks and hiss above the bell,
// so only the hit keeps its highs; the ringing after it is low-passed.
// Run: node cut_clock_bell.js <folder with the downloads> <output folder>
const l=require('./lib.js'),fs=require('fs');const [,,d,out]=process.argv;
const FROM=72.3,SECONDS=5.4,CUT=2200,FADE=3.4,PEAK=-3;
const lp=(x,sr,f)=>{for(const Q of [.541,1.307]){const w=2*Math.PI*f/sr,c=Math.cos(w),a=Math.sin(w)/2/Q,a0=1+a,b0=(1-c)/2/a0,b1=(1-c)/a0,a1=-2*c/a0,a2=(1-a)/a0;let x1=0,x2=0,y1=0,y2=0;x=x.map(v=>{const y=b0*v+b1*x1+b0*x2-a1*y1-a2*y2;x2=x1;x1=v;y2=y1;y1=y;return y})}return x};
const w=l.read(d+'/'+fs.readdirSync(d).find(f=>f.startsWith('577091_'))),sr=w.sr;
let m=w.c[0].map((v,i)=>(v+w.c[1][i])/2).slice(Math.round(FROM*sr),Math.round((FROM+SECONDS+.5)*sr));
m=l.hp(l.hp(m,sr,45),sr,45);
// the hit: the first 5 ms block that is much louder than the end of the stroke before it
const W=sr*.005|0,lv=k=>{let e=0;for(let i=0;i<W;i++)e+=m[k*W+i]**2;return l.db(e/W)};let k=20;while(lv(k)<-34)k++;
const s=k*W-Math.round(.006*sr),N=Math.round(SECONDS*sr)-s,low=lp(m,sr,CUT);console.log('hit at',(FROM+k*.005).toFixed(3),'length',(N/sr).toFixed(2));
let y=new Float64Array(N);for(let i=0;i<N;i++){const t=i/sr,wet=Math.min(1,Math.max(0,(t-.03)/.12));y[i]=m[s+i]*(1-wet)+low[s+i]*wet;
 if(t<.004)y[i]*=t/.004;const r=(N-i)/sr;if(r<FADE)y[i]*=.5-.5*Math.cos(Math.PI*r/FADE)}
const pk=y.reduce((q,v)=>Math.max(q,Math.abs(v)),0);y=y.map(v=>v*10**(PEAK/20)/pk);
fs.mkdirSync(out+'/clock/bell',{recursive:true});l.write(out+'/clock/bell/bell_01.wav',[y],sr);
