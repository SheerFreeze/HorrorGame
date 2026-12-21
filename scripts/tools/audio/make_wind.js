// Makes the two wind loops: evens out their loudness (the game adds its own gusts) and blends the ends together.
// Run: node make_wind.js <folder with the downloads> <output folder>
const l=require('./lib.js'),fs=require('fs');const [,,d,o]=process.argv;
const lp=(x,sr,f)=>{for(const Q of [.541,1.307]){const w=2*Math.PI*f/sr,c=Math.cos(w),a=Math.sin(w)/2/Q,a0=1+a,b0=(1-c)/2/a0,b1=(1-c)/a0,a1=-2*c/a0,a2=(1-a)/a0;let x1=0,x2=0,y1=0,y2=0;x=x.map(v=>{const y=b0*v+b1*x1+b0*x2-a1*y1-a2*y2;x2=x1;x1=v;y2=y1;y1=y;return y})}return x};
const loop=(x,sr,F)=>{F=Math.round(F*sr);const L=x.length-F,y=x.slice(0,L);for(let i=0;i<F;i++){const t=i/F*Math.PI/2;y[i]=x[i]*Math.sin(t)+x[L+i]*Math.cos(t)}return y};
// even: 0 leaves the loudness as recorded, 1 makes every second equally loud
const J=[{n:'wind_outside',id:'344975',a:.5,b:41.4,hp:60,even:.9,blend:4},{n:'wind_inside',id:'202519',a:20,b:88,hp:110,even:.65,blend:4}];
for(const j of J){const w=l.read(d+'/'+fs.readdirSync(d).find(f=>f.startsWith(j.id+'_')));let sr=w.sr,c=w.c;
 if(sr==96000){c=c.map(x=>lp(lp(x,sr,20000),sr,21000).filter((_,i)=>i%2==0));sr=48000}
 c=c.map(x=>l.hp(l.hp(x,sr,j.hp),sr,j.hp).slice(Math.round(j.a*sr),Math.round(j.b*sr)));
 const N=c[0].length,W=sr/2,n=Math.floor(N/W),e=[];for(let k=0;k<n;k++){let q=0;for(const x of c)for(let i=0;i<W;i++)q+=x[k*W+i]**2;e.push(l.db(q/W/2))}
 const s=e.map((_,k)=>{let q=0,m=0;for(let i=Math.max(0,k-2);i<=Math.min(n-1,k+2);i++){q+=e[i];m++}return q/m}),mean=s.reduce((a,b)=>a+b)/n;
 const g=i=>{const p=Math.max(0,Math.min(n-1.001,i/W-.5)),k=Math.floor(p),f=p-k;return 10**(-j.even*(s[k]*(1-f)+s[k+1]*f-mean)/20)};
 c=c.map(x=>loop(x.map((v,i)=>v*g(i)),sr,j.blend));
 let q=0,pk=0;for(const x of c)for(const v of x)q+=v*v;const G=10**(-24/20)/Math.sqrt(q/c[0].length/2);
 c=c.map(x=>x.map(v=>{v*=G;const a=Math.abs(v);if(a>.6)v=Math.sign(v)*(.6+.38*Math.tanh((a-.6)/.4));pk=Math.max(pk,Math.abs(v));return v}));
 const S=l.secs(c,sr).map(v=>v[0]);console.log(j.n,(c[0].length/sr).toFixed(1)+' s, seconds',Math.min(...S),'to',Math.max(...S),'dB, peak',(20*Math.log10(pk)).toFixed(1),'seam',Math.abs(c[0][0]-c[0][c[0].length-1]).toFixed(4),'bands',l.bands(c[0],sr).join(' | '));
 fs.mkdirSync(o+'/ambience/wind',{recursive:true});l.write(o+'/ambience/wind/'+j.n+'.wav',c,sr)}
