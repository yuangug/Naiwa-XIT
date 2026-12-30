// In-room lighting and rain. Store the transition origin, not a stream of droplets.
// sky = time of day (0..3) | rain (4). Milliseconds always come from the host service.
export function climate(now, owner) {
  return { rev:0, sky:0, at:now, start:[0,0,0], owner }
}
export function sample(c,now) {
  const t = Math.max(0,(now-c.at)/1000)
  const [i,w,p] = c.start
  if(!(c.sky & 4)) return [Math.max(0,i-.692*t), Math.max(0,w-.088*t), Math.max(0,p-.143*t)]
  const wet = Math.min(1,w+.305*t)
  const u = Math.max(0, Math.min(1,(wet-.12)/.72))
  const target = u*u*(3-2*u)
  const pool = p>target ? Math.max(target,p-.224*t) : Math.min(target,p+.224*Math.max(0,t-Math.max(0,.12-w)/.305))
  return [Math.min(1,i+.567*t),wet,pool]
}
export function change(c,now,player,request) {
  if (c.owner!==player || !Array.isArray(request) || request.length!==2 ||
      request[0]!==c.rev || !Number.isSafeInteger(request[1]) || request[1]<0 || request[1]>7 ||
      c.sky===request[1]) return false
  // Switching only the light never starts a new wetting/drying transition.
  if ((c.sky^request[1]) & 4) {
    c.start=sample(c,now)
    c.at=now
  }
  c.sky=request[1]
  c.rev++
  return true
}
export function view(c,now,player) {
  return [c.rev,c.sky,Math.max(0,Math.min(15000,now-c.at)),...c.start.map(x=>Math.round(10000*x)),c.owner===player?1:0]
}
