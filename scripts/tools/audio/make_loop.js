// Cuts a seamless loop out of a long synth bounce: finds the length near the wanted one at which the sound repeats best,
// then fades the end into the start. Run: node make_loop.js <in.wav> <out.wav> [start s=8] [length s=30] [peak dB=-10] [fade s=1] [shelf dB=0] [shelf Hz=70] [rms dB]
// With an rms level the loop is set by that instead of its peak, and what goes over -6 dBFS is bent round softly to stay under -1.
// The low shelf turns the bottom down before the level is set: a drone with nearly all its energy in the sub leaves no room for the rest.
const l=require('./lib.js');const [,,src,out,a='8',n='30',pk='-10',f='1',sh='0',shf='70',rms]=process.argv;
const w=l.read(src),sr=w.sr,S=Math.round(a*sr),F=Math.round(f*sr),want=Math.round(n*sr);
const shelf=(x,dB,f0)=>{if(!+dB)return x;const A=10**(dB/40),w0=2*Math.PI*f0/sr,cs=Math.cos(w0),al=Math.sin(w0)/2*Math.SQRT2,q=2*Math.sqrt(A)*al,a0=(A+1)+(A-1)*cs+q,b0=A*((A+1)-(A-1)*cs+q)/a0,b1=2*A*((A-1)-(A+1)*cs)/a0,b2=A*((A+1)-(A-1)*cs-q)/a0,a1=-2*((A-1)+(A+1)*cs)/a0,a2=((A+1)+(A-1)*cs-q)/a0;let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=b0*v+b1*x1+b2*x2-a1*y1-a2*y2;x2=x1;x1=v;y2=y1;y1=y;return y})};
const c=w.c.map(x=>shelf(l.hp(x,sr,15),sh,+shf)),m=c[0].map((v,i)=>(v+(c[1]?c[1][i]:v))/2);
// best match of the 2 s after the start against 2 s around start + length, searched 2 s either way, on a 4x thinned copy
const D=4,W=Math.round(2*sr/D);let best=[-2,want];
for(let L=want-2*sr;L<=want+2*sr;L+=D){if(S+L+W*D+F>m.length)break;let xy=0,xx=0,yy=0;for(let i=0;i<W;i++){const p=m[S+i*D],q=m[S+L+i*D];xy+=p*q;xx+=p*p;yy+=q*q}const r=xy/Math.sqrt(xx*yy+1e-20);if(r>best[0])best=[r,L]}
for(let L=best[1]-D;L<=best[1]+D;L++){let xy=0,xx=0,yy=0;for(let i=0;i<W*D;i++){const p=m[S+i],q=m[S+L+i];xy+=p*q;xx+=p*p;yy+=q*q}const r=xy/Math.sqrt(xx*yy+1e-20);if(r>best[0])best=[r,L]}
const [r,L]=best;let peak=0;
// the loop is S+F .. S+L+F; its last F samples fade into what came just before its first sample (equal gain when alike, equal power when not)
const o=c.map(x=>{const y=new Float64Array(L);for(let i=0;i<L;i++){y[i]=x[S+F+i];const k=i-(L-F);if(k>=0){const t=k/F,g=r>.5?[1-t,t]:[Math.cos(t*Math.PI/2),Math.sin(t*Math.PI/2)];y[i]=y[i]*g[0]+x[S+k]*g[1]}peak=Math.max(peak,Math.abs(y[i]))}return y});
let g=10**(pk/20)/peak,bent=0;const soft=v=>{const q=Math.abs(v);if(q<=.5)return v;bent++;return Math.sign(v)*(.5+.39*Math.tanh((q-.5)/.39))};
if(rms!==undefined){let e=0;o.forEach(y=>y.forEach(v=>e+=v*v));g=10**(rms/20)/Math.sqrt(e/o.length/L)}
l.write(out,o.map(y=>y.map(v=>rms===undefined?v*g:soft(v*g))),sr);if(bent)console.log(`bent round: ${(bent/o.length/L*100).toFixed(1)} % of the samples`);
console.log(`loop ${(L/sr).toFixed(3)} s from ${(+a+ +f).toFixed(2)} s, repeat match ${r.toFixed(3)}, ${w.c.length} ch ${sr} Hz, gain ${(20*Math.log10(g)).toFixed(1)} dB`);
