shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float clock = 5.0;
varying vec3 stone;
varying float glaze;
varying float pulse;
void vertex() {
	// All vertices in one piece have the same pivot and time. Spin as a
	// rigid fragment about its local tangent, not a per-vertex distortion.
	float radius = length(UV);
	vec2 axis = UV / max(radius, .0001);
	vec3 pivot = vec3(UV.x, .185, UV.y);
	float u = clamp((clock - UV2.x) / (.72 + .38 * UV2.y), 0., 1.);
	float k = smoothstep(0., 1., u);
	float theta = (1.-k) * (sin(radius * 39.3 + UV.y * 17.) * .7 + min(UV2.y,2.)*1.31);
	vec3 turn = normalize(vec3(-axis.y,.002,axis.x));
	vec3 rel = VERTEX - pivot;
	float co=cos(theta);
	float si=sin(theta);
	VERTEX = pivot + rel*co + cross(turn,rel)*si + turn*dot(turn,rel)*(1.-co);
	NORMAL = NORMAL*co + cross(turn,NORMAL)*si + turn*dot(turn,NORMAL)*(1.-co);
	VERTEX.xz -= axis * (1.-k) * min(radius*.8, .31+1.42*UV2.y);
	VERTEX.y += 4.*u*(1.-u)*UV2.y + sin(3.14159*clamp((u-.74)*3.846,0.,1.))*.038;
	stone = VERTEX;
	glaze = COLOR.a;
	pulse = min(1.,UV2.y*2.87) * (1.-smoothstep(.03,.5,u));
}
float grain(vec3 p) {
	vec3 q=fract(p*vec3(.1271,.1137,.1739));
	q+=dot(q,q.yxz+19.19);
	return fract((q.x+q.z)*q.y);
}
void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL=n;
	if (glaze < .09) {
		// Small remnants of water settle instead of reactivating the pool's
		// old water/collision volume. They reflect the live sky and lamps.
		float wave=sin(8.3*length(stone.xz)-clock*13.)*(1.-smoothstep(.5,4.,clock));
		vec2 flow=vec2(cos(7.4*stone.x+TIME*1.7),sin(stone.z*11.+TIME*1.24));
		NORMAL=normalize(n+vec3(flow.x,.0,flow.y)*(.021+.054*wave));
		ALBEDO=vec3(.036,.083,.097)+wave*.022;
		METALLIC=.38;ROUGHNESS=.135;
	} else {
		vec3 p=stone*vec3(1.,1.8,1.);
		float mineral=grain(floor(p*47.))-.5;
		float vein=smoothstep(.937,1.,sin(p.x*9.7+sin(14.*p.z)*.79+p.z*4.87+sin(3.*p.y)));
		float ao=mix(.47,1.,smoothstep(.144,.231,stone.y));
		ALBEDO=COLOR.rgb*ao*(.971+mineral*.136-.113*vein);
		METALLIC=.045;ROUGHNESS=clamp(.63-.38*glaze+mineral*.094,.15,.85);
		EMISSION=vec3(.158,.437,.52)*pulse;
	}
}
