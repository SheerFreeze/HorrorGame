// Turns an AIFF recording into a mono WAV the other scripts can read (left channel only).
// Run: node aiff_to_wav.js <input.aif> <output.wav>
const fs=require('fs'); // stands alone, without ./lib.js
const b=fs.readFileSync(process.argv[2]);let p=12,ch,bits,sr,d;while(p+8<=b.length){const id=b.toString('latin1',p,p+4),n=b.readUInt32BE(p+4);if(id=='COMM'){ch=b.readUInt16BE(p+8);bits=b.readUInt16BE(p+14);sr=b.readUInt32BE(p+18)/2**(31-(b.readUInt16BE(p+16)-16383))}if(id=='SSND')d=b.subarray(p+16,p+8+n);p+=8+n+(n&1)}
const by=bits/8,N=Math.floor(d.length/by/ch);console.log(ch,bits,sr,N/sr);const out=Buffer.alloc(44+N*4),x=new Float64Array(N);for(let i=0;i<N;i++)x[i]=d.readIntBE(i*by*ch,by)/2**(bits-1);
out.write('RIFF',0);out.writeUInt32LE(36+N*4,4);out.write('WAVEfmt ',8);out.writeUInt32LE(16,16);out.writeUInt16LE(3,20);out.writeUInt16LE(1,22);out.writeUInt32LE(sr,24);out.writeUInt32LE(sr*4,28);out.writeUInt16LE(4,32);out.writeUInt16LE(32,34);out.write('data',36);out.writeUInt32LE(N*4,40);x.forEach((v,i)=>out.writeFloatLE(v,44+i*4));fs.writeFileSync(process.argv[3],out)
