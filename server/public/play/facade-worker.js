// Dedicated to checksummed XBV4 tiles. Raw pieces never enter Cache Storage.
// A failure returns a null result so the stock Godot decoder can take over.
self.onmessage=async({data:{id,buf}})=>{
 try{
  const length=new DataView(buf).getUint32(0,true);
  if(!length||length>8388608)throw Error('tile length');
  const raw=new Uint8Array(length+4);
  const stream=new ReadableStream({start(c){c.enqueue(new Uint8Array(buf,4));c.close()}});
  const reader=stream.pipeThrough(new DecompressionStream('deflate')).getReader();
  let pos=4;
  for(;;){
   const {value,done}=await reader.read();
   if(done)break;
   raw.set(value,pos);
   pos+=value.byteLength;
  }
  if(pos!==raw.length)throw Error('tile size mismatch');
  new DataView(raw.buffer).setUint32(0,length|0x80000000,true);
  self.postMessage({id,raw},[raw.buffer]);
 }catch{self.postMessage({id,raw:null})}
};
