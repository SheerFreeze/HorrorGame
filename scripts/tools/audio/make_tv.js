// Generates the TV static and its two switch clicks. Needs no recordings.
// Run: node make_tv.js <output folder>
const l=require('./lib.js'),fs=require('fs');const out=process.argv[2];fs.mkdirSync(out,{recursive:true});const sr=48000,N=8*sr;
let s=20261221;const rnd=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296};const g=()=>Math.sqrt(-2*Math.log(rnd()+1e-12))*Math.cos(2*Math.PI*rnd());
const bi=(x,b0,b1,b2,a1,a2)=>{let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=b0*v+b1*x1+b2*x2-a1*y1-a2*y2;x2=x1;x1=v;y2=y1;y1=y;return y})};
const W=f=>2*Math.PI*f/sr;
const lp=(x,f,Q=.707)=>{const c=Math.cos(W(f)),a=Math.sin(W(f))/2/Q,z=1+a;return bi(x,(1-c)/2/z,(1-c)/z,(1-c)/2/z,-2*c/z,(1-a)/z)};
const pk=(x,f,Q,G)=>{const A=10**(G/40),c=Math.cos(W(f)),a=Math.sin(W(f))/2/Q,z=1+a/A;return bi(x,(1+a*A)/z,-2*c/z,(1-a*A)/z,-2*c/z,(1-a/A)/z)};
// run a filter over the loop twice and keep the second pass, so the loop has no seam
const loop=(x,f)=>{const d=new Float64Array(2*N);d.set(x);d.set(x,N);return f(d).slice(N)};
// smooth random curve that joins up at the ends; `n` points over the loop
const curve=n=>{const p=[...Array(n)].map(g);return i=>{const t=i/N*n,k=Math.floor(t),u=.5-.5*Math.cos(Math.PI*(t-k));return p[k%n]*(1-u)+p[(k+1)%n]*u}};
const rms=x=>{let e=0;for(const v of x)e+=v*v;return Math.sqrt(e/x.length)};
// noise tilted -3 dB per octave, small speaker response
let p=new Float64Array(N).map(g);p=loop(p,d=>{let a=0,b=0,c=0;return d.map(w=>{a=.99765*a+w*.099046;b=.963*b+w*.2965164;c=.57*c+w*1.0526913;return a+b+c+w*.1848})});
p=loop(p,d=>pk(pk(lp(l.hp(l.hp(d,sr,200),sr,200),7000),900,1.2,4),2600,1.5,3));const r=rms(p);
const c1=curve(44),c2=curve(13);p=p.map((v,i)=>v/r*10**((1.6*c1(i)+1.2*c2(i))/20));
// 60 Hz buzz with its overtones, 20 dB under the noise
let b=new Float64Array(N);for(let i=0;i<N;i++)for(let n=2;n<=24;n++)b[i]+=Math.sin(2*Math.PI*60*n*i/sr+n*n*.7)/n**.8;const rb=rms(b);
// sparse crackle, about 5 a second
let k=new Float64Array(N);for(let q=0;q<40;q++){const o=Math.floor(rnd()*N),h=(rnd()<.5?-1:1)*(2+4*rnd()),T=.0006+.002*rnd();for(let i=0;i<sr*.012;i++)k[(o+i)%N]+=h*g()*Math.exp(-i/sr/T)}k=loop(k,d=>lp(l.hp(d,sr,500),6000));
let x=p.map((v,i)=>v+b[i]/rb*.1+k[i]*.8);const R=rms(x);x=x.map(v=>{v*=10**(-20/20)/R;const q=Math.abs(v);return q>.5?Math.sign(v)*(.5+.39*Math.tanh((q-.5)/.39)):v});
l.write(out+'/tv_static.wav',[x],sr);let P=0;x.forEach(v=>P=Math.max(P,Math.abs(v)));
// 250 ms levels, and the step across the seam next to a normal step
const lv=[];for(let i=0;i<N;i+=sr/4)lv.push(20*Math.log10(rms(x.slice(i,i+sr/4))));let st=0;for(let i=1;i<N;i++)st+=(x[i]-x[i-1])**2;
console.log('static rms',(20*Math.log10(rms(x))).toFixed(1),'peak',(20*Math.log10(P)).toFixed(1),'250 ms levels',Math.min(...lv).toFixed(1),'to',Math.max(...lv).toFixed(1),'seam step',Math.abs(x[0]-x[N-1]).toFixed(3),'normal',Math.sqrt(st/N).toFixed(3),'bands',l.bands(x,sr).join(' | '));
// switch: two relay clicks 9 ms apart; off adds a small 110 Hz thump
for(const[n,off]of[['tv_on',0],['tv_off',1]]){const M=Math.round(sr*(off?.22:.09));let y=new Float64Array(M);for(const[t0,a]of[[0,1],[.009,off?.35:.6]])for(let i=Math.round(t0*sr);i<M;i++){const t=i/sr-t0;y[i]+=a*(.5*Math.sin(2*Math.PI*1750*t)*Math.exp(-t/.004)+.35*Math.sin(2*Math.PI*3150*t)*Math.exp(-t/.0025)+.4*g()*Math.exp(-t/.0012))}
 if(off)for(let i=0;i<M;i++){const t=i/sr;y[i]+=.35*Math.sin(2*Math.PI*110*t)*Math.min(1,t/.004)*Math.exp(-t/.045)}
 y=l.hp(y,sr,70);let q=0;y.forEach(v=>q=Math.max(q,Math.abs(v)));y=y.map((v,i)=>v/q*.5*Math.min(1,(M-i)/(.02*sr)));l.write(`${out}/${n}.wav`,[y],sr);console.log(n,(M/sr*1000)|0,'ms peak -6')}
