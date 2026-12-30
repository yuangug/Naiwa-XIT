// Godot Compatibility's depth pass has no fragment color attachment. On WebGL
// a still-selected color buffer makes the depth-only draw invalid. Apply the
// no-color draw mask solely to these programs on the game's own context.
function installDepthPass(canvas){
 const get=canvas.getContext.bind(canvas);
 canvas.getContext=function(...args){
  const gl=get(...args);
  if(!gl||args[0]!=='webgl2'||gl.xitDepth)return gl;
  gl.xitDepth=true;
  const depth=new WeakSet(),tested=new WeakSet(),masks=new WeakMap();
  // Track only the draw framebuffer and scissor capability changed by this
  // context. Emscripten can now swap without forcing a GPU round trip.
  let fb=gl.getParameter(gl.DRAW_FRAMEBUFFER_BINDING),pass=false,masked=false;
  const swap=gl.xitSwap={draw:fb,scissor:gl.isEnabled(gl.SCISSOR_TEST)};
  const enable=gl.enable.bind(gl),disable=gl.disable.bind(gl),drop=gl.deleteFramebuffer.bind(gl);
  gl.enable=function(cap){enable(cap);if(cap===gl.SCISSOR_TEST)swap.scissor=true};
  gl.disable=function(cap){disable(cap);if(cap===gl.SCISSOR_TEST)swap.scissor=false};
  gl.deleteFramebuffer=function(f){
   if(f===fb){clear();fb=swap.draw=null}
   if(f)masks.delete(f);drop(f)
  };
  canvas.addEventListener('webglcontextlost',()=>{gl.xitSwap=null});
  canvas.addEventListener('webglcontextrestored',()=>{
   fb=swap.draw=gl.getParameter(gl.DRAW_FRAMEBUFFER_BINDING);
   swap.scissor=gl.isEnabled(gl.SCISSOR_TEST);
   pass=masked=false;gl.xitSwap=swap;
  });
  const use=gl.useProgram.bind(gl),bind=gl.bindFramebuffer.bind(gl),buffers=gl.drawBuffers.bind(gl);
  const clear=()=>{if(masked){buffers(masks.get(fb)||[gl.COLOR_ATTACHMENT0]);masked=false;}};
  const apply=()=>{if(pass&&fb&&!masked){buffers([gl.NONE]);masked=true;}};
  // Never carry a depth-only program's draw mask across a colour clear.
  const clearBits=gl.clear.bind(gl),clearValues=gl.clearBufferfv.bind(gl);
  const blit=gl.blitFramebuffer.bind(gl);
  gl.blitFramebuffer=function(...args){
    if(!masked||!(args[8]&gl.COLOR_BUFFER_BIT))return blit(...args);
    clear();try{return blit(...args)}finally{apply()}
  };
  gl.clear=function(bits){
    if(!masked||!(bits&gl.COLOR_BUFFER_BIT))return clearBits(bits);
    clear();try{return clearBits(bits)}finally{apply()}
  };
  gl.clearBufferfv=function(kind,slot,...args){
    if(!masked||kind!==gl.COLOR)return clearValues(kind,slot,...args);
    clear();try{return clearValues(kind,slot,...args)}finally{apply()}
  };
  gl.bindFramebuffer=function(target,next){
   if(target===gl.READ_FRAMEBUFFER)return bind(target,next);
   clear();bind(target,next);fb=swap.draw=next;apply();
  };
  gl.drawBuffers=function(mask){
   if(fb)masks.set(fb,Array.from(mask));
   if(!masked)buffers(mask);
  };
  gl.useProgram=function(program){
   if(program&&!tested.has(program)){
    tested.add(program);
    if(program.xitDepthOnly===true)depth.add(program);
    const fs=program.xitDepthOnly===undefined&&(gl.getAttachedShaders(program)||[]).find(s=>gl.getShaderParameter(s,gl.SHADER_TYPE)===gl.FRAGMENT_SHADER);
    if(fs){
     const code=gl.getShaderSource(fs);
     if(code.includes('albedo_output_buffer')&&['frag_color','albedo_output_buffer','motion_vectors'].every(key=>gl.getFragDataLocation(program,key)===-1)){
      depth.add(program);
     }
    }
   }
   if(pass&&!depth.has(program))clear();
   pass=depth.has(program);use(program);apply();
  };
  return gl;
 };
}
window.installDepthPass=installDepthPass;
