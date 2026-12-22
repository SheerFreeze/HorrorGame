// Cuts a seamless loop out of a long synth bounce: finds the length near the wanted one at which the sound repeats best,
// then fades the end into the start. Run: node make_loop.js <in.wav> <out.wav> [start s=8] [length s=30] [peak dB=-10] [fade s=1]
const l=require('./lib.js');const [,,src,out,a='8',n='30',pk='-10',f='1']=process.argv;
const w=l.read(src),sr=w.sr,S=Math.round(a*sr),F=Math.round(f*sr),want=Math.round(n*sr);
const c=w.c.map(x=>l.hp(x,sr,15)),m=c[0].map((v,i)=>(v+(c[1]?c[1][i]:v))/2);
// best match of the 2 s after the start against 2 s around start + length, searched 2 s either way, on a 4x thinned copy
const D=4,W=Math.round(2*sr/D);let best=[-2,want];
for(let L=want-2*sr;L<=want+2*sr;L+=D){if(S+L+W*D+F>m.length)break;let xy=0,xx=0,yy=0;for(let i=0;i<W;i++){const p=m[S+i*D],q=m[S+L+i*D];xy+=p*q;xx+=p*p;yy+=q*q}const r=xy/Math.sqrt(xx*yy+1e-20);if(r>best[0])best=[r,L]}
for(let L=best[1]-D;L<=best[1]+D;L++){let xy=0,xx=0,yy=0;for(let i=0;i<W*D;i++){const p=m[S+i],q=m[S+L+i];xy+=p*q;xx+=p*p;yy+=q*q}const r=xy/Math.sqrt(xx*yy+1e-20);if(r>best[0])best=[r,L]}
const [r,L]=best;let peak=0;
// the loop is S+F .. S+L+F; its last F samples fade into what came just before its first sample (equal gain when alike, equal power when not)
const o=c.map(x=>{const y=new Float64Array(L);for(let i=0;i<L;i++){y[i]=x[S+F+i];const k=i-(L-F);if(k>=0){const t=k/F,g=r>.5?[1-t,t]:[Math.cos(t*Math.PI/2),Math.sin(t*Math.PI/2)];y[i]=y[i]*g[0]+x[S+k]*g[1]}peak=Math.max(peak,Math.abs(y[i]))}return y});
const g=10**(pk/20)/peak;l.write(out,o.map(y=>y.map(v=>v*g)),sr);
console.log(`loop ${(L/sr).toFixed(3)} s from ${(+a+ +f).toFixed(2)} s, repeat match ${r.toFixed(3)}, ${w.c.length} ch ${sr} Hz, gain ${(20*Math.log10(g)).toFixed(1)} dB`);
