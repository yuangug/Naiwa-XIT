// Continuous area of a repeated stripe over a screen pixel. Work from
// unwrapped metres/cells. Clamping to one period gives the DC limit at range.
float period_area(float t,float duty){
	return floor(t)*duty+min(fract(t),duty);
}
float band_aa(float cell,float start_at,float duty,float width_px){
	float w=clamp(width_px,.00075,1.);
	float h=fract(cell-start_at)+.5*w;
	return clamp((period_area(h,duty)-period_area(h-w,duty))/w,0.,1.);
}
float grid_aa(vec2 grid,vec2 duty){
	vec2 fw=fwidth(grid);
	float a=band_aa(grid.x,-.5*duty.x,duty.x,fw.x);
	float b=band_aa(grid.y,-.5*duty.y,duty.y,fw.y);
	return a+b-a*b;
}
float key_aa(vec2 grid){
	vec2 fw=fwidth(grid);
	return 1.-smoothstep(.18,.86,max(fw.x,fw.y));
}
// Filter the specular lobe, not the whole image. Flat faces keep their gloss.
float specular_aa(float r,vec3 n){
	vec3 dx=dFdx(n),dy=dFdy(n);
	float spread=min(.024,.118*(dot(dx,dx)+dot(dy,dy)));
	float alpha=r*r;
	return min(1.,sqrt(sqrt(alpha*alpha+spread)));
}
