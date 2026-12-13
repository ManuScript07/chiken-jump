// A curved reflection of the warm lamp and a narrower cool fill.
// Work in camera space so the falloff follows the sphere as the rig turns.
uniform vec4 ink : source_color = vec4(0.078, 0.058, 0.156, 1.0);
uniform vec4 enamel : source_color = vec4(0.29, 0.31, 0.48, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.86, 0.68, 1.0);

vec3 coat(vec3 n, vec3 view) {
	float light = max(0.0, dot(n, vec3(-0.49,0.68,0.54)));
	float rim = 1.0 - clamp(dot(view,n),0.0,1.0);
	float fill = max(0.0, dot(n,vec3(0.79,0.53,0.30)));
	float gleam = max(0.0, dot(n,normalize(view + vec3(-0.78,0.60,0.05))));
	vec3 body = mix(ink.rgb,enamel.rgb,light * light);
	body += vec3(0.19,0.30,0.54) * pow(fill,6.0);
	body += mix(vec3(0.78,0.36,0.15),vec3(0.47,0.58,0.86),smoothstep(-0.83,0.5,n.y)) * rim * rim;
	body += lamp.rgb * (0.32 * pow(gleam,16.0) + 0.69 * smoothstep(0.974,0.998,gleam));
	return body;
}
