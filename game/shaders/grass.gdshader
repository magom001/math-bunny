// Toon-трава для MultiMesh: каждый «пучок» — низкополигональный треугольник-лист.
// Низ темнее, верх светлее; верхушки качаются на ветру (vertex). Фаза ветра
// берётся из мировой позиции (MODEL_MATRIX), поэтому травинки колышутся вразнобой.
shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec4 base_color : source_color = vec4(0.31, 0.50, 0.27, 1.0);
uniform vec4 tip_color : source_color = vec4(0.53, 0.68, 0.36, 1.0);
uniform float blade_height = 0.42;
uniform float wind_amp = 0.065;
uniform float wind_speed = 1.35;

varying float v_up;
varying vec3 v_variation;

void vertex() {
	v_up = clamp(VERTEX.y / blade_height, 0.0, 1.0);
	v_variation = INSTANCE_CUSTOM.rgb;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = wp.x * 0.43 + wp.z * 0.37 + v_variation.b * 6.283;
	float breeze = sin(TIME * wind_speed + phase);
	float gust = sin(TIME * 0.42 + wp.z * 0.11) * 0.35;
	VERTEX.x += (breeze + gust) * wind_amp * v_up * v_up;
	VERTEX.z += cos(TIME * wind_speed * 0.73 + phase) * wind_amp * 0.35 * v_up;
}

void fragment() {
	vec3 blade_color = mix(base_color.rgb, tip_color.rgb, smoothstep(0.0, 1.0, v_up));
	float brightness = mix(0.92, 1.08, v_variation.r);
	vec3 sun_warmth = vec3(1.08, 0.99, 0.82);
	blade_color = mix(blade_color, blade_color * sun_warmth, v_variation.g * 0.22);
	ALBEDO = blade_color * brightness;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
