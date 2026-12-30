// Conservative visibility for WebGL. Treat only cells completely covered by
// one opaque face as blocked. Store its farthest depth, then require the
// nearest possible depth of the whole candidate box to lie behind every cell.
// A missing face, a window, an uncertain edge or a deformed block stays live.
export function createVista(data,w=152,h=86) {
 const n=data[0],first=1+n*10,off=new Uint8Array(n),shown=new Uint8Array(n),lookup=new Map();
 const bounds=new Float32Array(n*6),visible=new Uint16Array(n);
 for(let i=0;i<n;i++)lookup.set(data[1+i*10],i);
 const plane=new Float32Array(w*h),hw=w*.5,hh=h*.5;
 const control=new Float64Array(8),eq=new Float64Array(12);
 const stats={n,removed:0,checks:0,faces:0,active:0,ms:0};
 const saved=[];
 let previous=-1,mark=0;
 function cast(x,y,z,rx,ry,rz,ux,uy,uz,fx,fy,fz,fov,aspect) {
  let changed=false;
  for(let k=0;k<14;k++){
   const v=arguments[k];if(!Number.isFinite(v))return '';
   if(saved[k]!==v){saved[k]=v;changed=true}
  }
  if(!changed&&previous===mark)return '';
  // Above the rooftops no useful screens remain. Keep every draw in flight.
  if(y>40){
   let reset='';
   if(stats.active)for(let i=0;i<n;i++)if(shown[i]){shown[i]=0;reset+=data[1+i*10]+','}
   stats.active=stats.removed=stats.checks=stats.faces=stats.ms=0;
   previous=mark;return reset
  }
  previous=mark;
  const start=performance.now(),tan=Math.tan(fov*Math.PI/360);
  const scaleX=hw/(tan*aspect),scaleY=hh/tan;
  const ax=Math.abs(rx),ay=Math.abs(ry),az=Math.abs(rz);
  const bx=Math.abs(ux),by=Math.abs(uy),bz=Math.abs(uz);
  const cx=Math.abs(fx),cy=Math.abs(fy),cz=Math.abs(fz);
  let count=0,faces=0,changes='',hidden=0,savedTris=0;
  plane.fill(1e8);
  for(let i=0;i<n;i++){
   if(off[i])continue;
   const k=1+i*10,dx=data[k+1]-x,dy=data[k+2]-y,dz=data[k+3]-z;
   const l=data[k+4],b=data[k+5],d=data[k+6];
   const center=fx*dx+fy*dy+fz*dz,rdepth=cx*l+cy*b+cz*d;
   const far=center+rdepth,near=center-rdepth;
   if(far<.08)continue;
   const right=rx*dx+ry*dy+rz*dz,lr=ax*l+ay*b+az*d;
   const top=ux*dx+uy*dy+uz*dz,tb=bx*l+by*b+bz*d;
   if((Math.abs(right)-lr)*scaleX>hw*far||(Math.abs(top)-tb)*scaleY>hh*far)continue;
   if(near>18){
    const q=i*6;
    const x1=right-lr,x2=right+lr,y1=top-tb,y2=top+tb;
    bounds[q]=Math.max(0,Math.floor(hw+scaleX*x1/(x1>0?far:near)-.04));
    bounds[q+1]=Math.min(w-1,Math.floor(hw+scaleX*x2/(x2>0?near:far)+.04));
    bounds[q+2]=Math.max(0,Math.floor(hh+scaleY*y1/(y1>0?far:near)-.04));
    bounds[q+3]=Math.min(h-1,Math.floor(hh+scaleY*y2/(y2>0?near:far)+.04));
    bounds[q+4]=near-.14;
    visible[count++]=i;bounds[q+5]=1;
   }else if(shown[i]){shown[i]=0;changes+=data[k]+','}
   if(near>144||!data[k+8])continue;
   let t=first+data[k+7]*12;
   const end=t+data[k+8]*12;
   for(;t<end;t+=12){
    let depth=0,xmin=w,xmax=0,ymin=h,ymax=0;
    const edges=(data[t+6]===data[t+9]&&data[t+7]===data[t+10]&&data[t+8]===data[t+11])?3:4;
    for(let j=0;j<edges;j++){
     const a=t+j*3,X=data[a]-x,Y=data[a+1]-y,Z=data[a+2]-z;
     const D=fx*X+fy*Y+fz*Z;
     if(D<.12){depth=-1;break}
     const u=hw+scaleX*(rx*X+ry*Y+rz*Z)/D,v=hh+scaleY*(ux*X+uy*Y+uz*Z)/D;
     control[2*j]=u;control[2*j+1]=v;
     xmin=Math.min(u,xmin);xmax=Math.max(u,xmax);
     ymin=Math.min(v,ymin);ymax=Math.max(v,ymax);depth=Math.max(depth,D)
    }
    if(depth<=0||xmax-xmin<1.003||ymax-ymin<1.003||xmax<1||ymax<1||xmin>w-1||ymin>h-1)continue;
    const side=((control[2]-control[0])*(control[5]-control[1])-(control[3]-control[1])*(control[4]-control[0]))>0?1:-1;
    for(let j=0;j<edges;j++){
     const a=2*j,e=(j+1===edges?0:a+2);
     // Half-planes evaluated at the least covered corner of every pixel.
     const m=(control[a+1]-control[e+1])*side,q=(control[e]-control[a])*side;
     eq[3*j]=m;eq[3*j+1]=q;
     eq[3*j+2]=-m*control[a]-q*control[a+1]+Math.min(m,0)+Math.min(q,0)-.002*(Math.abs(q)+Math.abs(m))-.00001;
    }
    const last=Math.min(h-1,Math.floor(ymax-1));
    for(let r=Math.max(0,Math.ceil(ymin));r<=last;r++){
     let left=0,right=w-1;
     for(let e=0;e<edges*3;e+=3){
      const a=eq[e],f=eq[e+1]*r+eq[e+2];
      if(a>0)left=Math.max(left,-f/a);
      else if(a<0)right=Math.min(right,-f/a);
      else if(f<=0){right=-1;break}
     }
     const x0=Math.ceil(left),x1=Math.floor(right);
     for(let p=r*w+x0,stop=r*w+x1;p<=stop;p++)if(depth<plane[p])plane[p]=depth;
    }
    faces++
   }
  }
  for(let j=0;j<count;j++){
   const i=visible[j],o=i*6,a=bounds[o],b=bounds[o+1],c=bounds[o+2],d=bounds[o+3],near=bounds[o+4];
   let obscured=1;
   for(let r=c;r<=d&&obscured;r++){
    for(let m=r*w+a,stop=r*w+b;m<=stop;m++)if(plane[m]>=near){obscured=0;break}
   }
   if(obscured){hidden++;savedTris+=data[10+i*10]}
   if(obscured!==shown[i]){shown[i]=obscured;changes+=(obscured?-1:1)*data[1+i*10]+','}
  }
  // Restore tiles as soon as they leave the projection. A teleported camera
  // starts each view with the complete original model.
  if(stats.active){for(let i=0;i<n;i++)if(shown[i]&&!bounds[i*6+5]){shown[i]=0;changes+=data[1+i*10]+','}}
  for(let i=0;i<count;i++)bounds[visible[i]*6+5]=0;
  stats.active=hidden;stats.checks=count;stats.faces=faces;stats.removed=savedTris;
  stats.ms=performance.now()-start;
  return changes
 }
 function damaged(key){
  const i=lookup.get(key);if(i===undefined)return;
  off[i]=1;shown[i]=0;mark++
 }
 function restore(){off.fill(0);mark++}
 return {cast,damaged,restore,stats}
}


export async function registerVista(version){
 const reply=await fetch('/play/outlines.bin?v='+version);
 if(!reply.ok||!reply.body)return;
 const bytes=await new Response(reply.body.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
 const data=new Float32Array(bytes);
 if(!Number.isInteger(data[0])||data[0]!==2706||data.length!==543049)return;
 window.xitVisibility=createVista(data,232,132);
}
