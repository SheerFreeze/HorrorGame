// Builds a bullet going into a wall (a rock-on-wood crack over a drywall thump) and into a door (a crack over splintering wood).
// Run: node make_wall_hits.js <folder with the downloads> <output folder>   (writes hit_wall/ and hit_door/ in it)
const l=require('./lib.js'),fs=require('fs');const [,,d,out]=process.argv,SR=48000;
const lp=(x,sr,f)=>{const w=2*Math.PI*f/sr,c=Math.cos(w),a=Math.sin(w)/1.414,z=1+a;let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=((1-c)/2*v+(1-c)*x1+(1-c)/2*x2+2*c*y1-(1-a)*y2)/z;x2=x1;x1=v;y2=y1;y1=y;return y})};
// mono at 48 kHz
const load=id=>{const w=l.read(d+'/'+fs.readdirSync(d).find(f=>f.startsWith(id+'_')));let m=w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):w.c[0];if(w.sr==SR)return m;
 if(w.sr==96000)return lp(lp(m,w.sr,20000),w.sr,21000).filter((_,i)=>i%2==0);
 const n=Math.floor(m.length*SR/w.sr),y=new Float64Array(n);for(let i=0;i<n;i++){const t=i*w.sr/SR,k=Math.floor(t);y[i]=m[k]+(t-k)*((m[k+1]||0)-m[k])}return y};
// from 2 ms before the sound passes -30 dB of its peak, `ms` long, peak 1, with a fade out
const take=(x,from,to,ms,fade)=>{let c=x.slice(Math.round(from*SR),Math.round(to*SR));const p=c.reduce((q,v)=>Math.max(q,Math.abs(v)),0),s=c.findIndex(v=>Math.abs(v)>p*.0316);c=c.slice(Math.max(0,s-96),Math.max(0,s-96)+Math.round(ms/1000*SR));const fo=Math.round(fade/1000*SR);return c.map((v,i)=>v/p*Math.min(1,i/96)*(i>c.length-fo?.5-.5*Math.cos(Math.PI*(c.length-i)/fo):1))};
const mix=(a,ga,b,gb)=>{const y=new Float64Array(Math.max(a.length,b.length));a.forEach((v,i)=>y[i]+=v*ga);b.forEach((v,i)=>y[i]+=v*gb);return y};
// every take equally loud: -18 dB in its loudest 80 ms, K-weighting left out (these are short and bright)
const finish=(c,dir,i)=>{const W=Math.min(c.length,Math.round(.08*SR));let e=0,B=0;for(let k=0;k<c.length;k++){e+=c[k]**2;if(k>=W)e-=c[k-W]**2;B=Math.max(B,e)}const g=10**(-18/20)/Math.sqrt(B/W);let pk=0;
 c=c.map(v=>{v*=g;const q=Math.abs(v);if(q>.5)v=Math.sign(v)*(.5+.39*Math.tanh((q-.5)/.39));pk=Math.max(pk,Math.abs(v));return v});
 fs.mkdirSync(out+'/'+dir,{recursive:true});l.write(`${out}/${dir}/${dir}_0${i+1}.wav`,[c],SR);const x=new Float64Array(32768);x.set(c);console.log(dir,i+1,(c.length/SR*1000).toFixed(0)+'ms peak',(20*Math.log10(pk)).toFixed(1),'bands',l.bands(x,SR).join(' | '))};
const cracks=['319226','319228','319223','319227'].map(id=>take(l.hp(load(id),SR,150),0,1,120,60));
const fist=load('573697'),thump=take(lp(l.hp(fist,SR,50),SR,900),.15,.6,80,50);
const wood=l.hp(load('698544'),SR,150),splinters=[[3.25,3.9],[6.15,6.8],[7.15,7.9],[9.2,9.9]].map(([a,b])=>take(wood,a,b,220,120));
// the thump's peak 18 dB under the crack's (it lasts far longer, so it carries as much), a little different each time; the splinters 4 dB under
cracks.forEach((c,i)=>finish(mix(c,1,thump,.125*[1,.85,1.15,.95][i]),'hit_wall',i));
cracks.forEach((c,i)=>finish(mix(c,1,splinters[i],.63),'hit_door',i));
