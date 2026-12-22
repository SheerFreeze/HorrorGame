// Generates the sound of a dead telephone line: hiss and a faint mains hum, as heard through a handset (300 to 3400 Hz). Loops.
// Run: node make_phone_line.js <output folder, must exist>
const l=require('./lib.js');const sr=48000,N=4*sr;let s=5550123;const r=()=>{s=(s*1664525+1013904223)>>>0;return s/2147483648-1};
const lp=(x,f)=>{const w=2*Math.PI*f/sr,c=Math.cos(w),a=Math.sin(w)/1.414,z=1+a;let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=((1-c)/2*v+(1-c)*x1+(1-c)/2*x2+2*c*y1-(1-a)*y2)/z;x2=x1;x1=v;y2=y1;y1=y;return y})};
// filter the loop twice over and keep the second pass, so it has no seam
let d=new Float64Array(2*N);for(let i=0;i<N;i++)d[i]=d[i+N]=r();d=lp(lp(l.hp(l.hp(d,sr,300),sr,300),3400),3400).slice(N);
let e=0;for(const v of d)e+=v*v;const g=10**(-30/20)/Math.sqrt(e/N);
// hum: 120, 180, 240 and 300 Hz fit the loop exactly; 14 dB under the hiss
const x=d.map((v,i)=>v*g+10**(-44/20)*[120,180,240,300].reduce((q,f,k)=>q+Math.sin(2*Math.PI*f*i/sr+k)/(k+1),0));
l.write(process.argv[2]+'/line_dead.wav',[x],sr);let q=0;for(const v of x)q+=v*v;console.log('line_dead rms',(10*Math.log10(q/N)).toFixed(1),'seam step',Math.abs(x[0]-x[N-1]).toFixed(4));
