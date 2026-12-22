// Makes the stand-in for what is on the tape: a slow music-box tune, until the real recording exists.
// Run: node make_tape_stand_in.js <out.wav>
const l=require('./lib.js');const SR=48000,BEAT=.62;
// A minor, three-four; note names as semitones from A4, null is a rest.
const tune=[0,3,7,12,7,3, 0,3,8,12,8,3, -2,2,5,10,5,2, -4,0,3,8,3,0, 0,3,7,12,7,3, -2,2,5,10,7,5, 3,2,0,-2,-4,-5, 0,null,null,null,null,null];
const N=Math.round((tune.length*BEAT/2+3)*SR),x=new Float64Array(N);
tune.forEach((n,i)=>{if(n===null)return;const f=440*2**(n/12),s=Math.round(i*BEAT/2*SR);
 // a comb's tine: the note, and two partials that are not in tune with it, dying faster
 for(const [m,a,d] of [[1,1,1.1],[2.76,.35,.35],[5.4,.12,.12]])for(let k=0;k<d*5*SR&&s+k<N;k++){const t=k/SR;x[s+k]+=a*Math.sin(2*Math.PI*f*m*t)*Math.exp(-t/d)*Math.min(1,k/48)}});
let p=0;x.forEach(v=>p=Math.max(p,Math.abs(v)));l.write(process.argv[2],[x.map(v=>v/p*.5)],SR);console.log((N/SR).toFixed(1)+' s');
