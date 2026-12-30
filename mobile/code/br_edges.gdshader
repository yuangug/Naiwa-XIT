shader_type canvas_item;
render_mode unshaded;
// Only use the current transparent viewport. Filter high-contrast edges, not the campus or HUD.
float brightness(vec4 s) {
    return dot(s.rgb, vec3(0.25, 0.60, 0.15)) * s.a + 0.55 * s.a;
}
vec4 weighted(vec4 s) {
    return vec4(s.rgb * s.a, s.a);
}
void fragment() {
    vec2 px = TEXTURE_PIXEL_SIZE * 0.86;
    vec4 c = texture(TEXTURE, UV);
    vec4 l = texture(TEXTURE, UV - vec2(px.x, 0.0));
    vec4 r = texture(TEXTURE, UV + vec2(px.x, 0.0));
    vec4 u = texture(TEXTURE, UV - vec2(0.0, px.y));
    vec4 d = texture(TEXTURE, UV + vec2(0.0, px.y));
    float x = abs(brightness(l)-brightness(r));
    float y = abs(brightness(u)-brightness(d));
    float strength = smoothstep(0.13, 0.63, max(x,y));
    float weight = 0.20 + 0.60 * y / max(x+y,0.00001);
    vec4 edge = mix(weighted(l)+weighted(r),weighted(u)+weighted(d),weight)*0.5;
    vec4 final_color = mix(weighted(c),edge,0.33*strength);
    COLOR = vec4(final_color.rgb/max(0.0001,final_color.a),final_color.a);
}
