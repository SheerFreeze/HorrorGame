// The far-off crash of a changed room, the slow one and the Crawler on the ceiling, layered from recordings already used elsewhere.
// Run: node make_monsters.js <folder with the downloads> <output folder, e.g. assets/audio/monsters>. 189281 and 743258 have to be WAV (flac_to_wav.js).
const L=require('./layers.js');const [,,d,out]=process.argv;const P=L.piece(L.source(d)),{mix,room,lp}=L,save=(...a)=>L.save(out,...a);
const KNOCK=[4.10,8.31,11.49,14.90,21.62,22.26],KICK=[.54,2.56,4.56,6.56,8.53,10.58],FLESH=[.82,1.19,1.89];
const kick=(i,top,len=.35,st=0)=>P('586841',KICK[i%6],len,st,65,top,.7),knock=(i,st,top,len=.25)=>P('319213',KNOCK[i%6],len,st,90,top,.7);
// A piece of furniture is dragged, goes over, and small things roll after it: heard through walls, so dark and with the house ringing.
const crash=(k,small)=>lp(room(mix(3.2,
  [P('273377',[4.56,12.28,24.25][k],.5,-10,60,1500,.2,.15),.35],
  [kick(k,500,.5,-6),.5,.42],[P('698544',[9.28,.0,3.29][k],.6,-7,180,3000,.7),1,.42],[knock(k,-6,2600,.35),.8,.43],[P('824996',1.12,.5,-10,120,3000,.7),.35,.44],
  [P('698544',[7.21,6.19,9.28][k],.5,-4,200,3000,.7),.75,.66+.08*k],[kick(k+2,350,.35,-4),.25,.67+.08*k],
  ...small.map((t,i)=>[knock(i+k,-7+i*2,2600),.6*.75**i,t]),[P('778062',.42,.7,-7,400,3000,.7),.16,.85]),1.3,.6,1300),2000);
save('crash',-2,[crash(0,[1.05,1.22,1.33,1.40]),crash(1,[.98,1.31,1.45]),crash(2,[1.1,1.18,1.5,1.6,1.66])]);
// The slow one's step: a foot set down with all its weight, then the other dragged up to it.
save('slow_step',-3,[0,1,2,3,4,5].map(i=>mix(1.15,[kick(i,260,.4,-3),.65],[P('878285',[2.0,4.6,7.3,9.9,12.4,15.1][i],.45,-5,150,2000,.7),.6],[knock(i,-9,1300,.3),.75,.01],[P('273377',[2.66,5.51,8.15,12.91,16.61,22.73][i],.6,-7,120,1800,.5,.12),.4,.42])));
save('slow_breath',-6,[[.6,0],[3.0,1],[5.4,0]].map(([t])=>mix(2.1,[P('482827',t,2.1,-7,60,2200,.35,.25),1],[P('189281',t+25,2.1,-9,60,1200,.4,.3),.4])));
save('slow_come',-5,[lp(room(mix(4.2,[P('496131',2.2,3.0,-5,120,1800,.5,.5),1],[P('482827',.6,2.6,-8,100,1500,.5,.5),.5,.4]),1.6,.5,900),1800)]);
save('slow_hit',-3,[0,1,2].map(i=>mix(.9,[P('423301',FLESH[i],.45,-4,60,5000,.6),1],[P('633193',[.6,2.4,4.9][i],.85,-8,60,2500,.6,.03),.65,.06])));
save('slow_die',-3,[mix(4.6,[P('633193',.45,1.3,-10,50,2200,.5,.05),.8],[P('496131',6.0,2.6,-8,90,1500,.7,.3),.7,.7],[kick(0,300,.5,-6),1,2.55],[P('698544',9.28,.6,-10,50,1500,.7),.5,2.56],[kick(3,250,.4,-7),.5,2.83],[P('830016',15.3,1.7,-7,80,2500,.7,.2),.35,2.9])]);
save('slow_catch',-3,[mix(2.0,[P('496131',9.2,2.0,-3,130,4000,.35,.02),1],[P('389653',.1,1.6,-3,40,1500,.4,.02),.6],[kick(1,300,.4,-4),.8]) ]);
// The Crawler: nails that find a hold, one hand after the other; higher up the wall each time.
const nail=(i,st)=>P('698544',[.0,3.29,6.19,7.21,9.28][i%5],.09,st,900,8000,.7,.001);
const claw=(i,len,st)=>P('743258',.0,len,st,700,7000,.4,.004);
save('climb',-4,[0,1].map(k=>mix(1.5,...[0,.2,.36,.5,.62,.75,.85,.98].flatMap((t,i)=>[[nail(i+k,1+i*.5),.8-.05*i,t+.02*((i+k)%2)],[claw(i,.13,-5+(i+k)%3),.35,t+.03],[kick(i+k,220,.15,-2),.4-.04*i,t]]))));
save('scratch',-7,[0,1,2,3].map(k=>mix(.8,...[0,.13+.03*k,.3+.02*k].slice(0,2+k%2).flatMap((t,i)=>[[claw(i,.16,-7+k+i),.6,t],[nail(i+k,3+k),.8,t],[P('541081',[.66,1.65,5.35,6.29][k],.1,-2,300,6000,.7),.25,t+.05]]))));
save('land',-2,[0,1].map(k=>mix(.9,[kick(k,420,.4,-1),.7],[P('423301',FLESH[k],.3,-5,150,3500,.7),.6,.01],[knock(k+3,-7,2200),.9,.01],[kick(k+3,350,.25),.55,.09],[P('541081',[1.65,5.35][k],.25,-3,200,5000,.6),.4,.2])));
