// Cuts the three rain recordings, darkens them and makes seamless loops.
// Run: node make_rain.js <folder with the downloads> <output folder>
const l=require('./lib.js');const d=process.argv[2],o=process.argv[3];
const shelf=(x,sr,f0,g)=>{const A=10**(g/40),w=2*Math.PI*f0/sr,c=Math.cos(w),al=Math.sin(w)/2*Math.SQRT2,q=2*Math.sqrt(A)*al;const a0=(A+1)-(A-1)*c+q,b0=A*((A+1)+(A-1)*c+q)/a0,b1=-2*A*((A-1)+(A+1)*c)/a0,b2=A*((A+1)+(A-1)*c-q)/a0,a1=2*((A-1)-(A+1)*c)/a0,a2=((A+1)-(A-1)*c-q)/a0;let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=b0*v+b1*x1+b2*x2-a1*y1-a2*y2;x2=x1;x1=v;y2=y1;y1=y;return y})};
const cut=(c,sr,a,b)=>c.map(x=>x.slice(Math.round(a*sr),Math.round(b*sr)));
const loop=(x,sr,F)=>{F=Math.round(F*sr);const L=x.length-F,y=x.slice(0,L);for(let i=0;i<F;i++){const t=i/F*Math.PI/2;y[i]=x[i]*Math.sin(t)+x[L+i]*Math.cos(t)}return y};
const rms=c=>{let e=0,n=0;for(const x of c){for(const v of x)e+=v*v;n+=x.length}return Math.sqrt(e/n)};
const finish=(c,db)=>{const g=10**(db/20)/rms(c);let lim=0;const T=.6;const r=c.map(x=>x.map(v=>{v*=g;const a=Math.abs(v);if(a<=T)return v;lim++;return Math.sign(v)*(T+(1-T)*.95*Math.tanh((a-T)/(1-T)))}));console.log('  gain',(20*Math.log10(g)).toFixed(1),'dB, peaks rounded:',lim,'samples');return r};
const match=(c,sr,name)=>{ // darken until 3-8k matches the liked rain (-8.0)
 let lo=-24,hi=6,g;for(let i=0;i<9;i++){g=(lo+hi)/2;l.bands(shelf(c[0],sr,2500,g),sr)[3]>-8?hi=g:lo=g}
 console.log(name,'shelf at 2.5 kHz',g.toFixed(1),'dB');return c.map(x=>shelf(x,sr,2500,g))};
const rep=(n,c,sr)=>{const s=l.secs(c,sr);const x=c[0],e=x.length;let mx=0;for(let i=1;i<e;i++)mx=Math.max(mx,Math.abs(x[i]-x[i-1]));console.log('  ->',n,(e/sr).toFixed(1)+'s bands',l.bands(x,sr).join(' '),'| sec levels',Math.min(...s.map(v=>v[0])),'to',Math.max(...s.map(v=>v[0])),'| peak',Math.max(...s.map(v=>v[1])),'| seam step',Math.abs(x[0]-x[e-1]).toFixed(4),'(largest normal',mx.toFixed(3)+') | last/first sec',s[s.length-1][0],s[0][0]);l.write(o+'/rain_'+n+'.wav',c,sr)};
let w=l.read(d+'/56311__qk__rain_06.wav');let c=cut(w.c,w.sr,50,105);c=match(c,w.sr,'roof').map(x=>loop(x,w.sr,3));rep('roof',finish(c,-24),w.sr);
w=l.read(d+'/704395__jgxxx__rain-at-night-medium.wav');c=cut(w.c,w.sr,28,104);c=match(c,w.sr,'outside');const a=loop(c[0],w.sr,3),h=a.length>>1,b=a.map((_,i)=>a[(i+h)%a.length]),t=.35;c=[a.map((v,i)=>v*Math.cos(t)+b[i]*Math.sin(t)),a.map((v,i)=>v*Math.sin(t)+b[i]*Math.cos(t))];rep('outside',finish(c,-24),w.sr);
w=l.read(d+'/242889__samesamesame__rain-from-indoors-perfect-loop.wav');c=w.c.map(x=>loop(x,w.sr,1.5));console.log('inside');rep('inside',finish(c,-24),w.sr);
