// Cuts the thunder recordings into single thunders: mono, 48 kHz, levelled alike (the game sets how loud each is by its distance).
// Run: node make_thunder.js <folder with the downloads> <output folder, e.g. assets/audio/ambience/thunder>
const l=require('./lib.js'),fs=require('fs');const [,,d,out]=process.argv,SR=48000;
// name, Freesound number, start s, end s, fade in ms
const J=[['close_01','760214',0,13.6,3],['close_02','840628',0,12.5,3],
['medium_01','744722',1.6,8.8,300],['medium_02','361772',6.6,13.4,200],['medium_03','361772',13.3,23.5,100],['medium_04','200990',0,20.5,5],
['distant_01','581125',1.6,14.2,500],['distant_02','581125',15.4,20.3,300],['distant_03','683419',0,15.2,200]];
fs.mkdirSync(out,{recursive:true});
for(const [name,id,a,b,fin] of J){const w=l.read(d+'/'+fs.readdirSync(d).find(f=>f.startsWith(id+'_')));
 let m=w.c.length>1?w.c[0].map((v,i)=>(v+w.c[1][i])/2):Float64Array.from(w.c[0]);m=m.slice(Math.round(a*w.sr),Math.round(b*w.sr));
 if(w.sr!=SR){const r=w.sr/SR,n=Math.floor(m.length/r),y=new Float64Array(n),k=Math.max(1,Math.round(r));for(let i=0;i<n;i++){let s=0;const p=Math.floor(i*r);for(let j=0;j<k;j++)s+=m[p+j]||0;y[i]=s/k}m=y}
 m=l.hp(m,SR,25);
 // the loudest second goes to -14 dBFS RMS, bent round under -1 dBFS
 let e=0,B=0;for(let i=0;i<m.length;i++){e+=m[i]**2;if(i>=SR)e-=m[i-SR]**2;B=Math.max(B,e)}const g=10**(-14/20)/Math.sqrt(B/SR);
 const T=.7,top=10**(-1/20);let bent=0,pk=0;const fi=fin/1000*SR,fo=1.5*SR;
 const y=m.map((v,i)=>{let s=v*g*Math.min(1,i/fi)*(i>m.length-fo?.5-.5*Math.cos(Math.PI*(m.length-i)/fo):1);const q=Math.abs(s);if(q>T){s=Math.sign(s)*(T+(top-T)*Math.tanh((q-T)/(top-T)));bent++}pk=Math.max(pk,Math.abs(s));return s});
 l.write(`${out}/${name}.wav`,[y],SR);const bb=new Float64Array(131072);let mx=0,at=0;for(let i=0;i<y.length;i++)if(Math.abs(y[i])>mx){mx=Math.abs(y[i]);at=i}bb.set(y.subarray(at,at+131072));
 console.log(name,(y.length/SR).toFixed(1)+' s gain',(20*Math.log10(g)).toFixed(1),'peak',(20*Math.log10(pk)).toFixed(1),'bent',(bent/y.length*100).toFixed(2)+' %','bands',l.bands(bb,SR).join(' | '))}
