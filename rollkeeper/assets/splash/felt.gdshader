shader_type canvas_item;
// The green felt of the icon, filling the screen, with a soft light behind the dice.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 area = vec2(390.0, 844.0);
uniform vec4 light : source_color = vec4(0.263, 0.702, 0.522, 1.0);
uniform vec4 dark : source_color = vec4(0.043, 0.2, 0.149, 1.0);

void fragment() {
	vec2 at = UV * area;
	float far = length(at - area * vec2(0.5, 0.42)) / (length(area) * 0.6);
	vec3 weave = texture(grain, at / 420.0).rgb;
	float mean = dot(textureLod(grain, vec2(0.5), 20.0).rgb, vec3(0.2126, 0.7152, 0.0722));
	float cloth = mix(1.0, dot(weave, vec3(0.2126, 0.7152, 0.0722)) / max(mean, 0.01), 0.45);
	COLOR = vec4(mix(light.rgb, dark.rgb, smoothstep(0.0, 1.0, far)) * cloth, 1.0);
}
