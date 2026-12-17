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
flat out vec4 v_color;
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
flat in vec4 v_color;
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

void main()
{
	if (v_kind == 0)        // rectangle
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
	else                    // ball in two flat tones; shape: radius, then the tone of the crescent at its lower right
	{
		float r = v_shape.x;
		float lit = cover(length(v_uv + vec2(0.10, 0.12) * r) - r);
		o_color = vec4(mix(v_shape.yzw, v_color.rgb, lit), v_color.a * cover(length(v_uv) - r));
	}
}
`;
