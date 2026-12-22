// Builds the draft of what is on the old tape: a family at dinner, laughing, then screaming, and the screams
// turning into many deep voices. Bounced clean and at normal speed: the game slows it down, wobbles it and
// plays it through a small speaker. Run: node make_family_tape.js <folder with the downloads> <out.wav> [preview.wav]
// The preview is what the game will make of it (slowdown from halfway to 15 %, 150 Hz to 6 kHz), for listening outside the game.
const l=require('./lib.js'),fs=require('fs');const [,,d,out,preview]=process.argv,SR=48000,T=22,N=T*SR;
const dB=v=>10**(v/20),clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
// linear resampling: ratio 2 plays at half speed, an octave down
const rs=(x,r)=>{const n=Math.floor(x.length*r),y=new Float64Array(n);for(let i=0;i<n;i++){const t=i/r,k=Math.floor(t);y[i]=x[k]+(t-k)*((x[k+1]||0)-x[k])}return y};
const down=(x,semi)=>rs(x,2**(semi/12));
const unit=x=>{let e=0;for(const v of x)e+=v*v;const g=1/Math.sqrt(e/x.length+1e-20);return x.map(v=>v*g)};
const load=(id,a,b)=>{const w=l.read(d+'/'+fs.readdirSync(d).find(f=>f.startsWith(id+'_')));let m=w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):Float64Array.from(w.c[0]);if(w.sr!=SR)m=rs(m,SR/w.sr);return unit(l.hp(m.slice(Math.round(a*SR),Math.round(b*SR)),SR,90))};
const lp=(x,f)=>{const a=1-Math.exp(-2*Math.PI*f/SR);let y=0,z=0;return x.map(v=>{y+=a*(v-y);z+=a*(y-z);return z})};
const rev=x=>Float64Array.from(x).reverse();
// forwards, backwards, forwards..., joined with 0.3 s overlaps, to this many seconds
const fill=(x,secs)=>{const F=Math.round(.3*SR),n=Math.round(secs*SR),y=new Float64Array(n);let at=0,k=0;while(at<n){const p=k++%2?rev(x):x;for(let i=0;i<p.length&&at+i<n;i++)y[at+i]+=p[i]*Math.min(1,i/F,(p.length-i)/F);at+=p.length-F}return y};
const mix=new Float64Array(N);
// gain is a number of dB or a function of the tape's time in seconds giving dB
const put=(x,at,gain,fin=.02,fout=.05)=>{const s=Math.round(at*SR),a=fin*SR,b=fout*SR;for(let i=0;i<x.length&&s+i<N;i++){if(s+i<0)continue;const g=typeof gain=='function'?gain((s+i)/SR):gain;mix[s+i]+=x[i]*dB(g)*Math.min(1,i/a,(x.length-i)/b)}};
const ramp=(t0,v0,t1,v1)=>t=>v0+(v1-v0)*clamp((t-t0)/(t1-t0),0,1);

const dinner=load('325558',10,19),laugh=load('462799',0,11),woman=load('319258',1.3,8.2),man=load('481741',4.5,13.2),child=load('511320',0,7.9),group=load('249671',1.3,10.8);
const CUT=8.5;                                             // the moment the dinner stops
// 1. the dinner, and the family laughing over it, louder as it goes
put(dinner.slice(0,Math.round(CUT*SR)),0,-24,.4,.06);
put(laugh.slice(0,Math.round((CUT-2.2)*SR)),2.2,ramp(2.2,-22,7.5,-15),.8,.12);
// 2. print-through: an old tape lets the loud part be heard faintly one turn of the reel early
put(lp(woman.slice(0,SR),2000),CUT-.72,-30,.05,.2);
// 3. the screams, one after the other; each goes on to the end, forwards and backwards
const voices=[[woman,CUT,-12],[man,CUT+.9,-13],[child,CUT+1.6,-14],[group,CUT+2.1,-15]];
for(const [x,at,g] of voices){const whole=fill(x,T-at+1);put(whole,at,g,at==CUT?.004:.6,.3);
 // 4. the same scream under itself, lower and later each time; these come up as the tape goes on
 for(const [semi,late,rel] of [[3,.025,-3],[7,.045,-3],[12,.07,-2],[19,.11,-3]])put(down(whole,semi),at+late,ramp(CUT+1.5+semi*.12,g-40,CUT+5+semi*.2,g+rel),.3,.3)}
// 5. the laughing comes back an octave down, under the screams
put(down(fill(laugh,8),12),CUT+.6,ramp(CUT+.6,-40,16,-20),.5,.5);
// 6. a floor of the whole group two octaves down, dull
put(lp(down(group,24),700),CUT+1.2,ramp(CUT+1.2,-40,15,-16),.5,.5);
// 7. the tape itself: hiss, drop-outs, and a tape that cannot take the level
let seed=7;const rnd=()=>((seed=(seed*1103515245+12345)&0x7fffffff)/0x3fffffff)-1;
const hiss=l.hp(Float64Array.from({length:N},rnd),SR,1500);put(unit(hiss),0,-50,.2,.2);
for(const [at,len,depth] of [[5.1,.07,-14],[12.3,.09,-18],[14.9,.14,-20],[16.4,.06,-12]]){const a=Math.round(at*SR),n=Math.round(len*SR);for(let i=0;i<n;i++)mix[a+i]*=dB(depth*Math.sin(Math.PI*i/n))}
let loud=0;for(let i=Math.round(12*SR);i<16*SR;i++)loud+=mix[i]**2;const drive=dB(-9)/Math.sqrt(loud/(4*SR));       // the screams at -9 dB go into the saturation
let peak=0;const y=mix.map(v=>{const s=Math.tanh(v*drive*1.6)/1.6;peak=Math.max(peak,Math.abs(s));return s}).map(v=>v/peak*dB(-3));
l.write(out,[y],SR);
console.log('draft',T+' s, RMS per second:',l.secs([y],SR).map(v=>Math.round(v[0])).join(' '));
if(preview){ // what the game does: from halfway the speed falls in a straight line to 15 %, with wow; then the small speaker
 const p=new Float64Array(N);let pos=0;for(let i=0;i<N;i++){const t=i/SR,done=t/T,sp=done<.5?1:1+(.15-1)*(done-.5)/.5,wob=1+.003*(1+3*(1-sp)/.85)*Math.sin(2*Math.PI*.7*t);const k=Math.floor(pos);p[i]=k+1<N?y[k]+(pos-k)*(y[k+1]-y[k]):0;pos+=sp*wob}
 l.write(preview,[lp(l.hp(p,SR,150),6000)],SR);console.log('preview: the tape gets to',(pos/SR).toFixed(1),'s of the draft before it cuts off')}
