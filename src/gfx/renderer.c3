<*
 Batched drawing of rectangles, balls, the table and text with OpenGL 3.3 core (or ES 3.0).

 Everything is given in layout units: a 1920 x 1080 page that is scaled to fit the window and centred in it.
*>
module snooker::gfx;
import opengl, std::io;

faultdef SHADER_FAILED;

const float PAGE_W = 1920;
const float PAGE_H = 1080;

enum ShapeKind : char
{
	SOLID,
	ROUNDED,
	GLYPH,
	BALL,
	GLOW,
	TABLE,
}

struct Vertex
{
	float x, y;      // pixels
	float u, v;      // texture position, or distance from the centre of the shape
	uint color;
	float[4] shape;  // see the shader
	float kind;
}
$assert(Vertex::size == 40); // the attribute offsets in Renderer.init depend on it

const int MAX_QUADS = 4096;

struct Renderer
{
	uint program, vao, vbo, ibo;
	int u_viewport, u_tex;
	Vertex* verts;
	int quad_count;
	uint atlas;           // the glyph texture; the only one there is
	int fb_w, fb_h;       // window size in pixels
	float scale;          // pixels per layout unit
	float ox, oy;         // pixel position of the page's top left corner
}

fn uint? compile_shader(uint type, String header, String src) @private => @pool()
{
	uint s = gl::createShader(type);
	ZString text = string::tformat("%s%s", header, src).zstr_tcopy();
	gl::shaderSource(s, 1, (char**)&text, null);
	gl::compileShader(s);
	int ok;
	gl::getShaderiv(s, GL_COMPILE_STATUS, &ok);
	if (ok) return s;
	char[2048] log;
	int len;
	gl::getShaderInfoLog(s, log.len, &len, &log);
	io::eprintfn("shader: %s", (String)log[:len]);
	return SHADER_FAILED~;
}

fn void? Renderer.init(&self, bool gles)
{
	*self = {};
	String header = gles ? GLSL_ES : GLSL_CORE;
	uint vs = compile_shader(GL_VERTEX_SHADER, header, VERTEX_SHADER)!;
	uint fs = compile_shader(GL_FRAGMENT_SHADER, header, FRAGMENT_SHADER)!;
	self.program = gl::createProgram();
	gl::attachShader(self.program, vs);
	gl::attachShader(self.program, fs);
	gl::linkProgram(self.program);
	gl::deleteShader(vs);
	gl::deleteShader(fs);
	int ok;
	gl::getProgramiv(self.program, GL_LINK_STATUS, &ok);
	if (!ok)
	{
		char[2048] log;
		int len;
		gl::getProgramInfoLog(self.program, log.len, &len, &log);
		io::eprintfn("shader: %s", (String)log[:len]);
		return SHADER_FAILED~;
	}
	self.u_viewport = gl::getUniformLocation(self.program, "u_viewport");
	self.u_tex = gl::getUniformLocation(self.program, "u_tex");

	self.verts = mem::new_array(Vertex, MAX_QUADS * 4);
	gl::genVertexArrays(1, &self.vao);
	gl::bindVertexArray(self.vao);
	gl::genBuffers(1, &self.vbo);
	gl::bindBuffer(GL_ARRAY_BUFFER, self.vbo);
	uint[] idx = mem::new_array(uint, MAX_QUADS * 6);
	defer free(idx);
	for (uint q = 0; q < MAX_QUADS; q++)
	{
		uint[6] corners = { 0, 1, 2, 2, 3, 0 };
		foreach (i, c : corners) idx[q * 6 + (uint)i] = q * 4 + c;
	}
	gl::genBuffers(1, &self.ibo);
	gl::bindBuffer(GL_ELEMENT_ARRAY_BUFFER, self.ibo);
	gl::bufferData(GL_ELEMENT_ARRAY_BUFFER, uint::size * idx.len, idx.ptr, GL_STATIC_DRAW);
	int stride = Vertex::size;
	for (uint i = 0; i < 5; i++) gl::enableVertexAttribArray(i);
	gl::vertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, stride, (void*)(sz)0);
	gl::vertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, stride, (void*)(sz)8);
	gl::vertexAttribPointer(2, 4, GL_UNSIGNED_BYTE, GL_TRUE, stride, (void*)(sz)16);
	gl::vertexAttribPointer(3, 4, GL_FLOAT, GL_FALSE, stride, (void*)(sz)20);
	gl::vertexAttribPointer(4, 1, GL_FLOAT, GL_FALSE, stride, (void*)(sz)36);

	gl::genTextures(1, &self.atlas);
	gl::bindTexture(GL_TEXTURE_2D, self.atlas);
	gl::texImage2D(GL_TEXTURE_2D, 0, GL_R8, ATLAS_SIZE, ATLAS_SIZE, 0, GL_RED, GL_UNSIGNED_BYTE, null);
	gl::texParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
	gl::texParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
	gl::texParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
	gl::texParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
}

fn void Renderer.destroy(&self)
{
	gl::deleteTextures(1, &self.atlas);
	gl::deleteBuffers(1, &self.vbo);
	gl::deleteBuffers(1, &self.ibo);
	gl::deleteVertexArrays(1, &self.vao);
	gl::deleteProgram(self.program);
	free(self.verts);
}

fn void Renderer.begin(&self, int fb_w, int fb_h)
{
	self.fb_w = max(fb_w, 1);
	self.fb_h = max(fb_h, 1);
	self.scale = min(self.fb_w / PAGE_W, self.fb_h / PAGE_H);
	self.ox = (self.fb_w - PAGE_W * self.scale) * 0.5f;
	self.oy = (self.fb_h - PAGE_H * self.scale) * 0.5f;
	self.quad_count = 0;
	gl::viewport(0, 0, self.fb_w, self.fb_h);
	gl::enable(GL_BLEND);
	gl::blendFuncSeparate(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA, GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
	gl::clearColor(0, 0, 0, 1);
	gl::clear(GL_COLOR_BUFFER_BIT);
}

fn void Renderer.flush(&self)
{
	if (self.quad_count == 0) return;
	gl::useProgram(self.program);
	gl::uniform2f(self.u_viewport, self.fb_w, self.fb_h);
	gl::uniform1i(self.u_tex, 0);
	gl::activeTexture(GL_TEXTURE0);
	gl::bindTexture(GL_TEXTURE_2D, self.atlas);
	gl::bindVertexArray(self.vao);
	gl::bindBuffer(GL_ARRAY_BUFFER, self.vbo);
	gl::bufferData(GL_ARRAY_BUFFER, Vertex::size * self.quad_count * 4, self.verts, GL_STREAM_DRAW);
	gl::drawElements(GL_TRIANGLES, self.quad_count * 6, GL_UNSIGNED_INT, null);
	self.quad_count = 0;
}

<* One quad: p in pixels, uv for the same corners, a colour for the top and the bottom edge. *>
fn void Renderer.quad(&self, ShapeKind kind, Rect p, Rect uv, float[4] shape, Color top, Color bottom)
{
	if (self.quad_count == MAX_QUADS) self.flush();
	Vertex* v = &self.verts[self.quad_count * 4];
	self.quad_count++;
	float k = kind.ordinal;
	uint t = top.pack();
	uint b = bottom.pack();
	v[0] = { p.x, p.y, uv.x, uv.y, t, shape, k };
	v[1] = { p.right(), p.y, uv.right(), uv.y, t, shape, k };
	v[2] = { p.right(), p.bottom(), uv.right(), uv.bottom(), b, shape, k };
	v[3] = { p.x, p.bottom(), uv.x, uv.bottom(), b, shape, k };
}

<* From layout units to pixels. *>
fn Rect Renderer.px(&self, Rect r) => { self.ox + r.x * self.scale, self.oy + r.y * self.scale, r.w * self.scale, r.h * self.scale };

<* The window's whole area, also beside the page, graded from top to bottom. *>
fn void Renderer.background(&self, Color top, Color bottom)
{
	self.quad(SOLID, { 0, 0, self.fb_w, self.fb_h }, {}, {}, top, bottom);
}

fn void Renderer.rect(&self, Rect r, Color c) => self.quad(SOLID, self.px(r), {}, {}, c, c);

<* A shape around the centre of r (the quad is larger by margin pixels to leave room for soft edges). *>
fn void Renderer.centred(&self, ShapeKind kind, Rect r, float margin, float radius, float extra, Color top, Color bottom)
{
	Rect p = self.px(r);
	Rect uv = { -p.w * 0.5f - margin, -p.h * 0.5f - margin, p.w + 2 * margin, p.h + 2 * margin };
	float[4] shape = { p.w * 0.5f, p.h * 0.5f, min(radius * self.scale, min(p.w, p.h) * 0.5f), extra };
	self.quad(kind, p.grow(margin), uv, shape, top, bottom);
}

fn void Renderer.rounded(&self, Rect r, float radius, Color c) => self.centred(ROUNDED, r, 1, radius, 0, c, c);
fn void Renderer.rounded_graded(&self, Rect r, float radius, Color top, Color bottom) => self.centred(ROUNDED, r, 1, radius, 0, top, bottom);
fn void Renderer.outline(&self, Rect r, float radius, float width, Color c)
{
	self.centred(ROUNDED, r, 1, radius, max(width * self.scale, 1.0f), c, c);
}

<* A soft shadow or glow: fades from full to nothing within blur units around the edge of r. *>
fn void Renderer.glow(&self, Rect r, float radius, float blur, Color c)
{
	self.centred(GLOW, r, blur * self.scale, radius, blur * self.scale, c, c);
}

fn void Renderer.circle(&self, float cx, float cy, float radius, Color c)
{
	self.rounded({ cx - radius, cy - radius, 2 * radius, 2 * radius }, radius, c);
}

fn void Renderer.ring(&self, float cx, float cy, float radius, float width, Color c)
{
	self.outline({ cx - radius, cy - radius, 2 * radius, 2 * radius }, radius, width, c);
}

<* A ball; grey from 0 (as it is) to 1 (switched off). *>
fn void Renderer.ball(&self, float cx, float cy, float radius, Color c, float grey = 0)
{
	float r = radius * self.scale;
	Rect uv = { -r - 1, -r - 1, 2 * r + 2, 2 * r + 2 };
	Rect p = { self.ox + cx * self.scale + uv.x, self.oy + cy * self.scale + uv.y, uv.w, uv.h };
	self.quad(BALL, p, uv, { r, grey, 0, 0 }, c, c);
}

<* The empty table; r covers it including the rails (TABLE_MM_W x TABLE_MM_H). *>
const float TABLE_MM_W = 3569 + 2 * 150;
const float TABLE_MM_H = 1778 + 2 * 150;
fn void Renderer.table(&self, Rect r)
{
	Rect uv = { -TABLE_MM_W * 0.5f, -TABLE_MM_H * 0.5f, TABLE_MM_W, TABLE_MM_H };
	Color white = { 255, 255, 255, 255 };
	self.quad(TABLE, self.px(r), uv, { TABLE_MM_W / (r.w * self.scale), 0, 0, 0 }, white, white);
}
