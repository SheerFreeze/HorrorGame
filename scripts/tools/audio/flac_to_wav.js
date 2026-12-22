// Turns a FLAC recording into a WAV the other scripts can read (32-bit float, all channels).
// Run: node flac_to_wav.js <input.flac> <output.wav>
const fs=require('fs'); // stands alone, without ./lib.js
const b=fs.readFileSync(process.argv[2]);let p=0,buf=0,len=0;
const u=n=>{while(len<n){buf=buf*256+b[p++];len+=8}const d=2**(len-n),v=Math.floor(buf/d);buf-=v*d;len-=n;return v};
const s=n=>{const v=u(n);return v>=2**(n-1)?v-2**n:v};
const align=()=>{buf=0;len=0};
if(b.toString('latin1',0,4)!='fLaC')throw new Error('not a FLAC file');p=4;
let sr=0,ch=0,depth=0,total=0;for(let last=0;!last;){last=u(1);const type=u(7),n=u(24);if(type==0){u(16);u(16);u(24);u(24);sr=u(20);ch=u(3)+1;depth=u(5)+1;total=u(4)*2**32+u(32);p+=16}else p+=n}
const out=[...Array(ch)].map(()=>new Float64Array(total));let at=0;
const FIXED=[[],[1],[2,-1],[3,-3,1],[4,-6,4,-1]];
const residuals=(r,order)=>{const method=u(2),pb=method?5:4,esc=method?31:15,po=u(4),parts=1<<po;let i=order;for(let q=0;q<parts;q++){let count=(r.length>>po)-(q?0:order);const k=u(pb);if(k<esc)for(;count--;i++){let z=0;while(!u(1))z++;const v=z*2**k+(k?u(k):0);r[i]=v%2?-(v+1)/2:v/2}else{const n=u(5);for(;count--;i++)r[i]=n?s(n):0}}};
const predict=(r,coefs,shift)=>{const d=2**shift;for(let i=coefs.length;i<r.length;i++){let sum=0;for(let j=0;j<coefs.length;j++)sum+=r[i-1-j]*coefs[j];r[i]+=Math.floor(sum/d)}};
const subframe=(n,bits)=>{u(1);const type=u(6);let waste=0;if(u(1)){waste=1;while(!u(1))waste++}bits-=waste;const r=new Float64Array(n);
 if(type==0)r.fill(s(bits));else if(type==1)for(let i=0;i<n;i++)r[i]=s(bits);
 else if(type>=8&&type<=12){const o=type-8;for(let i=0;i<o;i++)r[i]=s(bits);residuals(r,o);predict(r,FIXED[o],0)}
 else if(type>=32){const o=type-31;for(let i=0;i<o;i++)r[i]=s(bits);const prec=u(4)+1,shift=s(5),c=[];for(let i=0;i<o;i++)c.push(s(prec));residuals(r,o);predict(r,c,shift)}
 else throw new Error('reserved subframe type');if(waste)for(let i=0;i<n;i++)r[i]*=2**waste;return r};
while(p<b.length&&at<total){if(u(14)!=0x3ffe)throw new Error('lost sync at byte '+p);u(1);u(1);const bc=u(4),sc=u(4),ca=u(4);u(3);u(1);
 let t=u(8);while(t>=192){u(8);t=(t*2)&255}
 const n=bc==1?192:bc<=5?576<<(bc-2):bc==6?u(8)+1:bc==7?u(16)+1:256<<(bc-8);if(sc==12)u(8);else if(sc==13||sc==14)u(16);u(8);
 let c=[];if(ca<8)for(let k=0;k<ch;k++)c.push(subframe(n,depth));
 else{const a=subframe(n,depth+(ca==9?1:0)),d=subframe(n,depth+(ca==9?0:1));
  if(ca==8)c=[a,a.map((v,i)=>v-d[i])];else if(ca==9)c=[a.map((v,i)=>v+d[i]),d];else{const R=a.map((v,i)=>v-Math.floor(d[i]/2));c=[R.map((v,i)=>v+d[i]),R]}}
 align();u(16);for(let k=0;k<ch;k++)out[k].set(c[k].subarray(0,Math.min(n,total-at)),at);at+=n}
const N=total,h=Buffer.alloc(44+N*ch*4);h.write('RIFF',0);h.writeUInt32LE(36+N*ch*4,4);h.write('WAVEfmt ',8);h.writeUInt32LE(16,16);h.writeUInt16LE(3,20);h.writeUInt16LE(ch,22);h.writeUInt32LE(sr,24);h.writeUInt32LE(sr*ch*4,28);h.writeUInt16LE(ch*4,32);h.writeUInt16LE(32,34);h.write('data',36);h.writeUInt32LE(N*ch*4,40);
const g=2**(depth-1);for(let i=0;i<N;i++)for(let k=0;k<ch;k++)h.writeFloatLE(out[k][i]/g,44+(i*ch+k)*4);fs.writeFileSync(process.argv[3],h);console.log(ch,'ch',sr,'Hz',depth,'bit',(N/sr).toFixed(2),'s');
