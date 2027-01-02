// Use the exact HDR panorama used by the sky in the active weather.
// The standard environment probe and screen-space reflections still supply
// the parallax of the lower hemisphere and the nearby architecture.
uniform sampler2D glass_sky : filter_linear_mipmap, repeat_enable;
uniform vec4 glass_curve;
vec3 glazing_sky(vec3 ray,vec3 fallback,float tilt){
	float a=asin(clamp(ray.y+tilt,-1.,1.));
	float az=atan(ray.z,ray.x)-atan(key_dir.z,key_dir.x);
	float h=max(.0,a);
	float bend=glass_curve.y*smoothstep(.0,.168,h)*(1.-smoothstep(.238,1.57,h));
	vec2 uv=vec2(az/TAU+glass_curve.x,.5-(h+bend)/PI);
	vec3 light=textureLod(glass_sky,uv,1.28).rgb*glass_curve.z;
	light=light*mix(vec3(.784,.928,1.047),vec3(1.093,.952,.917),glass_curve.w);
	light*=min(1.,2.24/max(.001,max(max(light.r,light.g),light.b)));
	vec3 seen=mix(vec3(.012,.037,.041),mix(fallback,light,.846),smoothstep(-.058,.122,a));
	return mix(seen,fallback,night);
}
