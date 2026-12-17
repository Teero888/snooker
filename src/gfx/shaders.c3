<*
 One shader draws everything, told apart by a kind per quad (ShapeKind in renderer.c3). Shapes are signed distances
 in pixels, so edges are smooth at any resolution. Works as GLSL 3.30 and as GLSL ES 3.00.
*>
module snooker::gfx;

const String GLSL_CORE = "#version 330 core\n";
const String GLSL_ES = "#version 300 es\nprecision highp float;\nprecision highp int;\n";

const String VERTEX_SHADER = `
layout(location = 0) in vec2 a_pos;
layout(location = 1) in vec2 a_uv;
layout(location = 2) in vec4 a_color;
layout(location = 3) in vec4 a_shape;
layout(location = 4) in float a_kind;
uniform vec2 u_viewport;
out vec2 v_uv;
out vec4 v_color;
flat out vec4 v_shape;
flat out int v_kind;
void main()
{
	gl_Position = vec4(a_pos.x / u_viewport.x * 2.0 - 1.0, 1.0 - a_pos.y / u_viewport.y * 2.0, 0.0, 1.0);
	v_uv = a_uv;
	v_color = a_color;
	v_shape = a_shape;
	v_kind = int(a_kind + 0.5);
}
`;

const String FRAGMENT_SHADER = `
in vec2 v_uv;
in vec4 v_color;
flat in vec4 v_shape;
flat in int v_kind;
uniform sampler2D u_tex;
out vec4 o_color;

float sd_box(vec2 p, vec2 b, float r)
{
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// 1 inside, 0 outside, with an edge one pixel wide.
float cover(float d) { return clamp(0.5 - d, 0.0, 1.0); }

float hash(vec2 p)
{
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p)
{
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// A polished ball lit from the upper left. p: pixels from its centre, r: radius, grey: 0 normal .. 1 switched off.
vec4 ball(vec2 p, float r, vec3 base, float grey)
{
	float d = length(p) - r;
	vec2 q = p / r;
	float z = sqrt(max(0.0, 1.0 - dot(q, q)));
	vec3 n = vec3(q.x, -q.y, z);
	vec3 light = normalize(vec3(-0.45, 0.62, 0.72));
	float diffuse = max(dot(n, light), 0.0);
	vec3 c = base * (0.30 + 0.85 * diffuse);
	c *= mix(0.5, 1.0, smoothstep(0.0, 0.5, z));
	c += vec3(0.03, 0.12, 0.07) * max(-n.y, 0.0) * (1.0 - z) * 1.6;   // light thrown back by the cloth
	vec3 h = normalize(light + vec3(0.0, 0.0, 1.0));
	float s = max(dot(n, h), 0.0);
	c += vec3(1.0, 0.98, 0.93) * (pow(s, 110.0) * 0.95 + pow(s, 14.0) * 0.13);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(0.07, 0.11, 0.09) + mix(vec3(lum), c, 0.35) * 0.32, grey);
	return vec4(c, cover(d));
}

// The table seen from above, the baulk end on the left. p: millimetres from the centre spot, px: millimetres per pixel.
vec4 table(vec2 p, float px)
{
	const vec2 HALF = vec2(1784.5, 889.0);   // playing area 3569 x 1778 mm
	const float CUSHION = 52.0;
	const float RAIL = 150.0;
	float outer = sd_box(p, HALF + vec2(RAIL), 95.0);
	float face = sd_box(p, HALF, 0.0);

	// Wood, with the grain along each rail
	bool long_rail = abs(p.y) - HALF.y > abs(p.x) - HALF.x;
	vec2 g = long_rail ? p : p.yx + vec2(5000.0);
	float grain = noise(vec2(g.x * 0.0035, g.y * 0.05)) * 0.65 + noise(vec2(g.x * 0.011, g.y * 0.17)) * 0.35;
	vec3 wood = mix(vec3(0.17, 0.062, 0.032), vec3(0.37, 0.155, 0.075), grain);
	float across = clamp((face - CUSHION) / (RAIL - CUSHION), 0.0, 1.0);
	wood *= 0.62 + 0.62 * sin(3.14159 * across);
	wood += vec3(0.16, 0.10, 0.06) * smoothstep(0.16, 0.0, abs(across - 0.36)) * 0.45;

	// Cloth under the lamp
	vec2 lamp = p / (HALF * vec2(1.25, 1.35));
	float lit = 1.18 - 0.52 * dot(lamp, lamp);
	vec3 cloth = vec3(0.035, 0.375, 0.185) * lit;
	cloth *= 0.965 + 0.07 * noise(p * 0.11) * smoothstep(9.0, 2.0, px) + 0.035 * noise(p * vec2(0.004, 0.02));
	vec3 c = cloth;

	// Lines: the baulk-line 737 mm from the bottom cushion and the D with a radius of 292 mm
	vec2 d = p - vec2(-HALF.x + 737.0, 0.0);
	float width = max(2.5, 0.75 * px);
	float line = abs(d.x) - width;
	if (d.x < 0.0) line = min(line, abs(length(d) - 292.0) - width);
	c = mix(c, vec3(0.80, 0.86, 0.78), cover(line / px) * 0.62);

	c *= 1.0 - 0.42 * smoothstep(-42.0, 0.0, face);                    // shadow of the cushions

	if (face > 0.0)
	{
		float k = clamp(face / CUSHION, 0.0, 1.0);
		float side = long_rail ? (p.y < 0.0 ? 0.72 : 1.28) : (p.x < 0.0 ? 0.86 : 1.12);
		vec3 cushion = vec3(0.04, 0.40, 0.20) * mix(1.12, 0.62, k * k) * mix(1.0, side, 1.0 - k * 0.4);
		c = mix(cushion, c, cover(face / px + 0.5));
		c = mix(c, wood, cover((CUSHION - face) / px));
	}

	// Pockets with a brass rim where they cut into the rails
	vec2 a = abs(p);
	float corner = length(a - (HALF + vec2(30.0))) - 78.0;
	float middle = length(a - vec2(0.0, HALF.y + 62.0)) - 64.0;
	float pocket = min(corner, middle);
	float rim = cover((pocket - 20.0) / px) * smoothstep(0.0, 14.0, face);
	vec3 brass = mix(vec3(0.40, 0.28, 0.11), vec3(0.86, 0.68, 0.34), 0.5 + 0.5 * sin(atan(p.y, p.x) * 3.0 + pocket * 0.16));
	c = mix(c, brass * 0.85, rim);
	c *= 1.0 - 0.45 * smoothstep(34.0, 0.0, pocket) * step(face, 0.0);
	c = mix(c, vec3(0.012, 0.016, 0.014) + vec3(0.03) * smoothstep(-60.0, 0.0, pocket), cover(pocket / px));
	return vec4(c, cover(outer / px));
}

void main()
{
	if (v_kind == 0)        // flat or graded rectangle
	{
		o_color = v_color;
	}
	else if (v_kind == 1)   // rounded rectangle; shape: half width, half height, radius, line width (0: filled)
	{
		float d = sd_box(v_uv, v_shape.xy, v_shape.z);
		float a = cover(d);
		if (v_shape.w > 0.0) a *= cover(-(d + v_shape.w));
		o_color = vec4(v_color.rgb, v_color.a * a);
	}
	else if (v_kind == 2)   // glyph
	{
		o_color = vec4(v_color.rgb, v_color.a * texture(u_tex, v_uv).r);
	}
	else if (v_kind == 3)   // ball; shape: radius, grey
	{
		vec4 b = ball(v_uv, v_shape.x, v_color.rgb, v_shape.y);
		o_color = vec4(b.rgb, b.a * v_color.a);
	}
	else if (v_kind == 4)   // soft shadow or glow; shape: half width, half height, radius, blur
	{
		float d = sd_box(v_uv, v_shape.xy, v_shape.z);
		float a = 1.0 - smoothstep(-v_shape.w, v_shape.w, d);
		o_color = vec4(v_color.rgb, v_color.a * a * a);
	}
	else                    // table; shape: millimetres per pixel
	{
		vec4 t = table(v_uv, v_shape.x);
		o_color = vec4(t.rgb, t.a * v_color.a);
	}
	// A trace of noise keeps the dark gradients from showing bands.
	if (v_kind != 2) o_color.rgb += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
}
`;
