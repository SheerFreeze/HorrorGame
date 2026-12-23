// Makes the stand-in heartbeat: one "lub-dub", two soft thumps with no click. Run: node make_heartbeat.js <out.wav>
const l=require('./lib.js');const sr=48000,n=Math.round(.55*sr),y=new Float64Array(n);
// start s, pitch from Hz, to Hz, decay s, level
for(const [at,f0,f1,dec,g] of [[.01,62,44,.07,1],[.27,74,52,.05,.7]]){let ph=0;for(let i=0;i<n-at*sr;i++){const t=i/sr,f=f1+(f0-f1)*Math.exp(-t/.03);ph+=2*Math.PI*f/sr;
 y[Math.round(at*sr)+i]+=g*Math.sin(ph)*Math.exp(-t/dec)*Math.min(1,t/.008)}}
let pk=0;for(const v of y)pk=Math.max(pk,Math.abs(v));const k=10**(-6/20)/pk;for(let i=0;i<n;i++)y[i]*=k*Math.min(1,(n-i)/(.05*sr));
l.write(process.argv[2],[y],sr);console.log((n/sr).toFixed(2)+' s, peak -6 dBFS');
