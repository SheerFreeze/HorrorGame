// Drawers, small furniture doors, the fridge and the attic hatch, layered from recordings already used elsewhere in the game.
// Run: node make_openers.js <folder with the downloads> <output folder, e.g. assets/audio/openers>
const l=require('./lib.js'),fs=require('fs');const [,,d,out]=process.argv;const SR=48000,files={};
const open=id=>files[id]??=(()=>{const w=l.read(d+'/'+fs.readdirSync(d).find(n=>n.startsWith(id+'_')&&n.endsWith('.wav')));return{sr:w.sr,m:w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):w.c[0]}})();
const bq=(x,b0,b1,b2,a1,a2)=>{let x1=0,x2=0,y1=0,y2=0;return x.map(v=>{const y=b0*v+b1*x1+b2*x2-a1*y1-a2*y2;x2=x1;x1=v;y2=y1;y1=y;return y})};
const lp=(x,f)=>{const w=2*Math.PI*f/SR,c=Math.cos(w),a=Math.sin(w)/1.414,a0=1+a;return bq(x,(1-c)/2/a0,(1-c)/a0,(1-c)/2/a0,-2*c/a0,(1-a)/a0)};
const norm=x=>{const p=x.reduce((m,v)=>Math.max(m,Math.abs(v)),1e-9);return x.map(v=>v/p)};
// one piece: file, second it begins, seconds long in the result, semitones, high-pass, low-pass, share of it that fades out
const P=(id,t,len,st,hi,lo,fade=.5)=>{const{sr,m}=open(id),q=sr/SR*2**(st/12),N=Math.round(len*SR),x=new Float64Array(N);for(let i=0;i<N;i++){const p=t*sr+i*q,k=p|0;x[i]=(m[k]||0)*(1-p+k)+(m[k+1]||0)*(p-k)}const y=lp(l.hp(l.hp(x,SR,hi),SR,hi),lo),fo=Math.round(N*fade);for(let k=0;k<144;k++)y[k]*=k/144;for(let k=0;k<fo;k++)y[N-1-k]*=.5-.5*Math.cos(Math.PI*k/fo);return norm(y)};
const shape=(x,f)=>norm(x.map((v,i)=>v*f(i/x.length)));
const mix=(sec,...parts)=>{const o=new Float64Array(Math.round(sec*SR));for(const[x,g,at=0]of parts){const s=Math.round(at*SR);x.forEach((v,i)=>{if(s+i<o.length)o[s+i]+=v*g})}const n=Math.round(.01*SR);for(let k=0;k<n;k++)o[o.length-1-k]*=k/n;return o};
const save=(name,db,list)=>{fs.mkdirSync(out+'/'+name,{recursive:true});list.forEach((x,i)=>l.write(`${out}/${name}/${name}_0${i+1}.wav`,[norm(x).map(v=>v*10**(db/20))],SR));console.log(name,list.length,(list[0].length/SR).toFixed(2)+'s',l.bands(Float64Array.from({length:65000},(_,k)=>list[0][k]||0),SR).join('/'))};
const KNOCK=[4.11,8.32,11.5,14.91,21.63,22.27],KICK=[.55,2.57,4.57,6.57,8.54,10.59];
const knock=(i,st,lo,len=.18)=>P('319213',KNOCK[i%6]-.01,len,st,120,lo,.7),kick=(i,lo,len=.22)=>P('586841',KICK[i%6],len,0,55,lo,.7);
// a drawer runs fast at first and slows down
const slows=t=>Math.min(1,t*12)*(1-t)**.8;
save('drawer_slide',-6,[4.56,8.15,12.28,14.59,24.25].map((t,i)=>mix(.46,[shape(P('273377',t,.46,-3,130,2200,.2),slows),1],[shape(P('19289',[1.8,2.3,4.6,5.4,6.1][i],.46,-2,200,1800,.2),slows),.35])));
save('drawer_stop',-9,[0,1,2,3].map(i=>mix(.2,[knock(i,-5,1800),1])));
save('drawer_shut',-4,[2,3,4,5].map(i=>mix(.26,[knock(i,-6,2500,.2),1],[kick(i,200),.6])));
save('metal_slide',-7,[2.3,4.88,9.87].map((t,i)=>mix(.46,[shape(P('197892',t,.46,-5,250,5000,.2),slows),1],[shape(P('273377',[4.56,8.15,12.28][i],.46,-6,130,1500,.2),slows),.5])));
save('metal_shut',-4,[0,1,2].map(i=>mix(.4,[P('824996',1.12,.38,-6-i,150,5000,.7),1],[kick(i,220),.7],[knock(i,-8,1500),.4])));
save('door_catch',-10,[3.7,.04,3.93].map(t=>mix(.12,[P('583240',t,.11,-2,500,6000,.7),1])));
save('door_creak',-8,[1.95,5.45,11.85,21.55].map(t=>mix(.45,[P('345311',t,.45,3,300,6000,.4),1])));
save('door_shut',-6,[0,2,3,5].map((i,k)=>mix(.22,[knock(i,-3,3500),1],[P('583240',[3.7,.04,3.93,3.7][k],.1,-1,500,6000,.7),.3,.012])));
save('rattle',-7,[[.62,0],[.95,-1.5]].map(([t,st])=>mix(.4,[P('164670',t,.4,st,250,6000,.3),1])));
// the fridge: the rubber seal lets go, and what stands in the door clinks
save('fridge_open',-6,[0,1].map(i=>mix(.8,[P('273377',[2.66,5.51][i],.16,-9,100,900,.5),.7],[kick(i,300,.16),1,.05],[P('778062',[.42,.9][i],.5,-1,1200,7000,.6),.16,.22])));
save('fridge_shut',-4,[2,3].map((i,k)=>mix(.7,[kick(i,350),1],[P('569541',[1.8,9.74][k],.2,-2,120,1200,.7),.5],[P('778062',[.42,.9][k],.55,0,1200,7000,.7),.2,.015])));
// the hatch: catch, then hinge and springs for 1.3 s; the ladder runs out faster and faster for 0.7 s; it hits the floor
const swell=t=>.25+.75*Math.sin(Math.PI*t)**.7;
const hinge=(t,s)=>[[shape(P('393801',t,1.3,-4,90,3500,.15),swell),1],[shape(P('878152',s,1.3,-9,250,2500,.2),swell),.4]];
save('hatch_swing',-4,[mix(1.35,...hinge(1.2,.3),[P('583240',8.84,.35,-5,150,4000,.7),.7])]);
const runs=t=>.15+.85*t**1.5;
save('hatch_ladder',-5,[mix(.7,[shape(P('197892',2.3,.7,-7,200,4500,.04),runs),1],[shape(P('878152',1.0,.7,-7,300,3000,.04),runs),.5],[shape(P('273377',8.15,.7,-6,130,1500,.04),runs),.5])]);
save('hatch_drop',-2,[mix(.9,[kick(6%6,400,.3),1],[knock(4,-8,2500,.25),.8],[P('583240',8.84,.4,-7,120,4000,.7),.7,.01],[P('583240',3.7,.3,-6,200,4000,.7),.3,.16],[P('197892',4.9,.6,-6,250,4000,.8),.25,.05])]);
save('hatch_shut',-3,[mix(.6,[kick(3,300,.3),1],[knock(5,-7,2200,.25),.8],[P('583240',8.84,.35,-4,150,4500,.7),.5,.02])]);
save('hatch_locked',-6,[mix(.7,[P('164670',.6,.7,-6,120,3500,.3),1],[kick(1,250,.2),.35])]);
