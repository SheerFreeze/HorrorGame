// Generates the three takes of a bulb blowing. Needs no recordings.
// Run: node make_bulb_pop.js <output folder, must exist>
const l=require('./lib.js');const sr=48000,M=sr*.45|0;let s=77;const r=()=>{s=(s*1664525+1013904223)>>>0;return s/2147483648-1};
for(let v=0;v<3;v++){const y=new Float64Array(M);const F=[2310,3470,4890,6120,7730].map(f=>f*(1+.09*r()));for(let i=0;i<M;i++){const t=i/sr;y[i]=1.0*r()*Math.exp(-t/.0018)+.55*r()*Math.exp(-t/.012)+.7*Math.sin(2*Math.PI*(150-300*Math.min(t,.2))*t)*Math.exp(-t/.03);F.forEach((f,k)=>{y[i]+=.16*Math.sin(2*Math.PI*f*t+k)*Math.exp(-t/(.07-.009*k))});
 // glass settling
 for(const[t0,f]of[[.09+.02*v,5200],[.16+.015*v,6400],[.21+.03*v,4700]])if(t>t0)y[i]+=.05*Math.sin(2*Math.PI*f*(1+.05*v)*(t-t0))*Math.exp(-(t-t0)/.016)}
 let z=l.hp(y,sr,70),p=0;z.forEach(q=>p=Math.max(p,Math.abs(q)));z=z.map((q,i)=>q/p*.6*Math.min(1,(M-i)/(.05*sr)));l.write(process.argv[2]+`/bulb_pop_0${v+1}.wav`,[z],sr)}
