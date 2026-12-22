// Builds the draft of what is on the line when the upstairs phone is answered: an open line, slow breathing
// close to the mouthpiece that sinks in pitch, a growl coming up under it, far screams, and the line overloading.
// 9 s mono, already in a telephone's band (300 Hz to 3.4 kHz), because it is heard at the ear and not through a bus.
// Run: node make_phone_call.js <folder with the breathing and growls> <folder with the family tape's downloads> <out.wav>
const l=require('./lib.js'),fs=require('fs');const [,,d,d2,out]=process.argv,SR=48000,T=9,N=T*SR;
const dB=v=>10**(v/20),clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
const rs=(x,r)=>{const n=Math.floor(x.length*r),y=new Float64Array(n);for(let i=0;i<n;i++){const t=i/r,k=Math.floor(t);y[i]=x[k]+(t-k)*((x[k+1]||0)-x[k])}return y};
const down=(x,semi)=>rs(x,2**(semi/12));
const unit=x=>{let e=0;for(const v of x)e+=v*v;const g=1/Math.sqrt(e/x.length+1e-20);return x.map(v=>v*g)};
const load=(dir,id,a,b)=>{const w=l.read(dir+'/'+fs.readdirSync(dir).find(f=>f.startsWith(id+'_')));let m=w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):Float64Array.from(w.c[0]);if(w.sr!=SR)m=rs(m,SR/w.sr);return unit(l.hp(m.slice(Math.round(a*SR),Math.round(b*SR)),SR,60))};
const lp=(x,f)=>{const a=1-Math.exp(-2*Math.PI*f/SR);let y=0,z=0;return x.map(v=>{y+=a*(v-y);z+=a*(y-z);return z})};
const mix=new Float64Array(N);
const put=(x,at,gain,fin=.05,fout=.1)=>{const s=Math.round(at*SR),a=fin*SR,b=fout*SR;for(let i=0;i<x.length&&s+i<N;i++){if(s+i<0)continue;const g=typeof gain=='function'?gain((s+i)/SR):gain;mix[s+i]+=x[i]*dB(g)*Math.min(1,i/a,(x.length-i)/b)}};
const ramp=(t0,v0,t1,v1)=>t=>v0+(v1-v0)*clamp((t-t0)/(t1-t0),0,1);
// a throat's flutter: the level shakes at this many times a second
const flutter=(x,hz,depth)=>x.map((v,i)=>v*(1-depth*(.5+.5*Math.sin(2*Math.PI*hz*i/SR))));

const slow1=load(d,'619900',2.6,5.4),slow2=load(d,'619900',17.6,21.6),heavy=load(d,'482827',0,7.5),growl=load(d,'496131',3.6,8.4),rumble=load(d,'389653',0,1.0),family=load(d2,'249671',1.3,10.8);
// 1. slow breathing, close; the second breath already has itself underneath, lower
put(slow1,.5,-2,.2,.3);
put(slow2,3.0,-3,.2,.3);put(down(slow2,5),3.03,-5,.3,.3);put(down(slow2,12),3.06,-4,.4,.4);
// 2. the heavy breathing comes in and sinks
put(heavy,4.2,ramp(4.2,-22,7.5,-10),.5,.1);put(down(heavy,7),4.25,ramp(4.5,-26,8,-9),.5,.1);
// 3. the growl under it, a fourth down and fluttering, then an octave under that
put(flutter(down(growl,5),27,.6),3.4,ramp(3.4,-36,8.2,-7),.6,.05);
put(flutter(down(growl,17),19,.5),4.6,ramp(4.6,-36,8.6,-8),.6,.05);
for(const at of [5.2,6.6,7.7])put(down(rumble,12),at,ramp(5,-18,8,-10),.1,.3);
// 4. far behind: the family, four times slower
put(lp(down(family,24),1500),3.8,ramp(3.8,-34,8.5,-17),1,.05);
// 5. the line itself: hiss, and crackle that gets worse
let seed=11;const rnd=()=>((seed=(seed*1103515245+12345)&0x7fffffff)/0x3fffffff)-1;
put(unit(Float64Array.from({length:N},rnd)),0,-26,.02,.02);
for(let t=.2;t<T;t+=.05+Math.abs(rnd())*(.9-.08*t)){const a=Math.round(t*SR),n=30+Math.floor(Math.abs(rnd())*90),g=dB(-22+t*1.4)*Math.sqrt(N/1);for(let i=0;i<n&&a+i<N;i++)mix[a+i]+=rnd()*.06*dB(t*1.4)*(1-i/n)}
// 6. it comes right up to the mouthpiece: the last second is pushed into the line's limit
let loud=0;for(let i=6*SR;i<8*SR;i++)loud+=mix[i]**2;const drive=dB(-14)/Math.sqrt(loud/(2*SR));
const push=ramp(7.8,0,8.9,12);
let y=mix.map((v,i)=>Math.tanh(v*drive*dB(push(i/SR))*2)/2);
// the telephone: 300 Hz to 3.4 kHz, both twice, then its own small limit
y=lp(lp(l.hp(l.hp(y,SR,300),SR,300),3400),3400);
let peak=0;for(const v of y)peak=Math.max(peak,Math.abs(v));y=y.map((v,i)=>Math.tanh(v/peak*1.5)/Math.tanh(1.5)*dB(-3)*Math.min(1,i/(.01*SR),(N-i)/(.004*SR)));
l.write(out,[y],SR);
console.log('phone line',T+' s, RMS per second:',l.secs([y],SR).map(v=>Math.round(v[0])).join(' '));
for(const t of [1,4,6,8]){const b=new Float64Array(32768);b.set(y.subarray(t*SR,t*SR+32768));console.log(' ',t+' s bands',l.bands(b,SR).join(' | '))}
