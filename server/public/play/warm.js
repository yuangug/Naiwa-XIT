// Populate the graphics driver's program cache with *the same sources* that
// Godot will request. No GL objects, render state or quality settings are
// substituted. Unsupported devices simply use Godot's ordinary compiler.
const wait=ms=>new Promise(r=>setTimeout(r,ms));
export function warm(canvas,version,report,mobile=false){
 return new Promise((resolve,reject)=>{
  compileAndHandOff(canvas,version,report,mobile,resolve).then(resolve,e=>{
   console.warn('着色器缓存不可用',e?.message);reject(e)
  });
 });
}
async function compileAndHandOff(canvas,version,report,mobile,unblock){
 const start=performance.now();
 const gl=canvas.getContext('webgl2',{alpha:false,depth:true,stencil:false,antialias:false,premultipliedAlpha:true,preserveDrawingBuffer:true,powerPreference:'high-performance',failIfMajorPerformanceCaveat:false,desynchronized:false});
 if(!gl)return;
 const ext=gl.getExtension('KHR_parallel_shader_compile');
 if(!ext)return;
 // All GL work stays on the game's own context. After a timeout, unlinked
 // programs are neither handed to Godot nor deleted under KHR's poll.
 const finishing=new Set();
 const dispose=program=>{
  if(gl.isContextLost())return;
  if(gl.getProgramParameter(program,ext.COMPLETION_STATUS_KHR))gl.deleteProgram(program);
  else finishing.add(program);
 };
 const reclaim=()=>{
  if(!finishing.size)return;
  const until=performance.now()+15000;
  const tick=()=>{
   if(gl.isContextLost()||performance.now()>until){finishing.clear();return}
   for(const p of finishing){
    if(gl.getProgramParameter(p,ext.COMPLETION_STATUS_KHR)){
     gl.deleteProgram(p);finishing.delete(p);
    }
   }
   if(finishing.size)setTimeout(tick,120);
  };
  setTimeout(tick,120);
 };
 const resources=[],shaders=new Map(),ready=new Map(),byCode=new Map(),keys=new WeakMap();
 // refcounts cover both shaders in every not-yet-consumed program, including duplicates.
 // Once the last pair is claimed the source text is no longer needed for exact lookups.
 const sourcesById=[],unclaimed=[],depthOutput=new Set();
 const release=id=>{
  if(--unclaimed[id]===0){
   const code=sourcesById[id];
   if(byCode.get(code)===id)byCode.delete(code);
   sourcesById[id]=null;
  }
 };
 const stages=new Map(),stats=window.xit.shaders={used:0,miss:0,stages:0};
 gl.xitPrograms={
  lookup:code=>byCode.get(code),
  shader:id=>{
   const shader=stages.get(id);
   if(shader){stages.delete(id);stats.stages++}
   return shader
  },
  take:(a,b)=>{
   if(a==null||b==null){stats.miss++;return null}
   const id=a*65536+b,reverse=b*65536+a;
   const key=ready.has(id)?id:reverse,queue=ready.get(key);
   if(queue?.length){const hit=queue.pop();if(!queue.length)ready.delete(key);stats.used++;release(a);release(b);return hit}
   stats.miss++;return null;
  }
 };
 try{
  const q=new URLSearchParams(location.search);
  const battle=q.get('survival')==='1'||/^[A-HJ-NP-Z2-9]{6}$/i.test(q.get('battle')||'');
  stats.battle=battle;
  const source=(mobile?'phone':'programs')+(battle?'-br':'');
  const res=await fetch('/play/'+source+'.bin?v='+version);
  if(!res.ok||!res.body)return;
  const {dictionary,sources,programs:all,primary}=await new Response(res.body.pipeThrough(new DecompressionStream('gzip'))).json();
  // Godot uses an alternate shader header on WebKit and GPUs without
  // OVR_multiview. The runtime only adopts byte-identical shader sources.
  const emulate=mobile&&!gl.getSupportedExtensions()?.some(n=>/^OVR_multiview2?$/.test(n));
  stats.emulatedViews=!!emulate;
  const glsl=(kind,index)=>{
   if(shaders.has(index))return shaders.get(index);
   let code=sources[index].map(row=>dictionary[row]).join('');
   if(emulate)code=code.replace(/#if defined\(GL_OVR_multiview2\)\n#extension GL_OVR_multiview2 : require\n#elif defined\(GL_OVR_multiview\)\n#extension GL_OVR_multiview : require\n#endif\n(?:layout\(num_views=2\) in;\n)?#define ViewIndex gl_ViewID_OVR/g,'#define EMULATE_MULTIVIEW');
   const shader=gl.createShader(kind);
   sourcesById[index]=code;

   if(kind===gl.FRAGMENT_SHADER&&code.includes('albedo_output_buffer'))depthOutput.add(index);
   gl.shaderSource(shader,code);gl.compileShader(shader);shaders.set(index,shader);byCode.set(code,index);return shader;
  };
  const end=mobile?primary||all.length:Math.min(primary||all.length,battle?277:356);
  for(const [v,f] of all){
   unclaimed[v]=(unclaimed[v]||0)+1;unclaimed[f]=(unclaimed[f]||0)+1;
  }
  const batches=[all.slice(0,end)];
  if(end<all.length)batches.push(all.slice(end));
  stats.total=all.length;stats.finished=0;stats.deferred=0;
  for(let phase=0;phase<batches.length;phase++){
   const programs=batches[phase],batch=performance.now();
   if(gl.isContextLost())break;
   const pending=new Set();
  let index=0,failures=0,completed=0;
  // Delay all synchronous validation until the parallel-link pass is idle.
  const larger=(navigator.deviceMemory||4)>=8;
  const maxQueue=phase?(larger?66:20):mobile?(larger?24:9):(larger?48:17);
  const linked=[];
  while((index<programs.length||pending.size)&&!gl.isContextLost()){
   let current=performance.now();
   for(const p of pending){
    if(gl.getProgramParameter(p,ext.COMPLETION_STATUS_KHR)){
     linked.push(p);
     pending.delete(p);completed++;
    }
   }
   while(index<programs.length&&pending.size<maxQueue){
    const [v,f]=programs[index++],program=gl.createProgram();
    gl.attachShader(program,glsl(gl.VERTEX_SHADER,v));
    gl.attachShader(program,glsl(gl.FRAGMENT_SHADER,f));
    keys.set(program,v*65536+f);gl.linkProgram(program);pending.add(program);resources.push(program);
    if(performance.now()-current>(phase?11:7))break;
   }
   if(!phase)report(completed,programs.length);
   const budget=phase?60000:mobile?45000:140000;
   if(performance.now()-batch>budget){
    index=programs.length;
    if(performance.now()-batch>budget+2400)break;
   }
   // Flush a new batch without blocking the main thread for completion.
   if(index<programs.length||pending.size){
    if(pending.size<maxQueue)gl.flush();
    await wait(pending.size<maxQueue?4:9);
   }
  }
  for(const p of linked){
     if(!gl.getProgramParameter(p,gl.LINK_STATUS))failures++;
     else {
      const key=keys.get(p),v=Math.floor(key/65536),f=key%65536;

      p.xitDepthOnly=depthOutput.has(f)&&['frag_color','albedo_output_buffer','motion_vectors'].every(name=>gl.getFragDataLocation(p,name)===-1);
      if(!ready.has(key))ready.set(key,[]);
      ready.get(key).push(p);
     }
  }
  stats.finished+=completed-failures;
  // The engine consumes independent shader handles once only. Every published pair
  // remains in ready, and all outstanding references participate in release().
  for(const program of resources)if(!ready.get(keys.get(program))?.includes(program))dispose(program);
  resources.length=0;
  for(const [id,s] of shaders){
   if(!gl.isContextLost()&&unclaimed[id]>0&&sourcesById[id]!=null){
    if(!stages.has(id))stages.set(id,s);
    else gl.deleteShader(s);
   }else gl.deleteShader(s);
  }
  shaders.clear();
  if(!phase){
   console.log("Campus shaders",completed,"of",all.length,"in",Math.round(performance.now()-start),"ms, unsupported",failures);
   // Submit the first part of the final queue in this same event turn.
   unblock();
  }else stats.deferred=Math.round(performance.now()-batch);
  if(pending.size||completed<programs.length)break;
  }
 }finally{
  for(const program of resources)if(!ready.get(keys.get(program))?.includes(program))dispose(program);
  for(const [id,s] of shaders)if(stages.get(id)!==s)gl.deleteShader(s);
  shaders.clear();resources.length=0;reclaim();
 }
}
