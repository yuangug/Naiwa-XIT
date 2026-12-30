// Populate the graphics driver's program cache with *the same sources* that
// Godot will request. No GL objects, render state or quality settings are
// substituted. Unsupported devices simply use Godot's ordinary compiler.
const wait=ms=>new Promise(r=>setTimeout(r,ms));
export async function warm(canvas,version,report,mobile=false){
 const start=performance.now();
 const gl=canvas.getContext('webgl2',{alpha:false,depth:true,stencil:false,antialias:false,premultipliedAlpha:true,preserveDrawingBuffer:true,powerPreference:'high-performance',failIfMajorPerformanceCaveat:false,desynchronized:false});
 if(!gl)return;
 const ext=gl.getExtension('KHR_parallel_shader_compile');
 if(!ext)return;
 const resources=[],shaders=new Map(),ready=new Map(),byCode=new Map(),keys=new WeakMap();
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
   if(queue?.length){const hit=queue.pop();if(!queue.length)ready.delete(key);stats.used++;if(!ready.size)byCode.clear();return hit}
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
  const {dictionary,sources,programs}=await new Response(res.body.pipeThrough(new DecompressionStream('gzip'))).json();
  // Godot uses an alternate shader header on WebKit and GPUs without
  // OVR_multiview. The runtime only adopts byte-identical shader sources.
  const emulate=mobile&&!gl.getSupportedExtensions()?.some(n=>/^OVR_multiview2?$/.test(n));
  stats.emulatedViews=!!emulate;
  const glsl=(kind,index)=>{
   if(shaders.has(index))return shaders.get(index);
   let code=sources[index].map(row=>dictionary[row]).join('');
   if(emulate)code=code.replace(/#if defined\(GL_OVR_multiview2\)\n#extension GL_OVR_multiview2 : require\n#elif defined\(GL_OVR_multiview\)\n#extension GL_OVR_multiview : require\n#endif\n(?:layout\(num_views=2\) in;\n)?#define ViewIndex gl_ViewID_OVR/g,'#define EMULATE_MULTIVIEW');
   const shader=gl.createShader(kind);
   gl.shaderSource(shader,code);gl.compileShader(shader);shaders.set(index,shader);byCode.set(code,index);return shader;
  };
  const pending=new Set();
  let index=0,failures=0,completed=0;
  const maxQueue=mobile?((navigator.deviceMemory||4)>=6?9:5):((navigator.deviceMemory||4)>=8?18:9);
  while((index<programs.length||pending.size)&&!gl.isContextLost()){
   let current=performance.now();
   for(const p of pending){
    if(gl.getProgramParameter(p,ext.COMPLETION_STATUS_KHR)){
     if(!gl.getProgramParameter(p,gl.LINK_STATUS))failures++;
     else {
      const key=keys.get(p),fs=shaders.get(key%65536);
      p.xitDepthOnly=gl.getShaderSource(fs).includes('albedo_output_buffer')&&['frag_color','albedo_output_buffer','motion_vectors'].every(name=>gl.getFragDataLocation(p,name)===-1);
      if(!ready.has(key))ready.set(key,[]);
      ready.get(key).push(p);
     }
     pending.delete(p);completed++;
    }
   }
   while(index<programs.length&&pending.size<maxQueue){
    const [v,f]=programs[index++],program=gl.createProgram();
    gl.attachShader(program,glsl(gl.VERTEX_SHADER,v));
    gl.attachShader(program,glsl(gl.FRAGMENT_SHADER,f));
    keys.set(program,v*65536+f);gl.linkProgram(program);pending.add(program);resources.push(program);
    if(performance.now()-current>7)break;
   }
   report(completed,programs.length);
   if(performance.now()-start>(mobile?45000:140000))break;
   await wait(pending.size<maxQueue?4:36);
  }
  console.log('Campus shaders',completed,'of',programs.length,'in',Math.round(performance.now()-start),'ms, unsupported',failures);
 }finally{
  for(const p of resources)if(!ready.get(keys.get(p))?.includes(p))gl.deleteProgram(p);
  // Keep only real, validated shaders. Transfer each handle at most once.
  for(const [id,s] of shaders){
   if(!gl.isContextLost()&&gl.getShaderParameter(s,gl.COMPILE_STATUS))stages.set(id,s);
   else gl.deleteShader(s)
  }
 }
}
