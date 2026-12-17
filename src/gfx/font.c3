<*
 Text. Glyphs are rendered by stb_truetype at exactly the size they are shown in and kept in one texture, so text is
 as sharp as the screen allows. The texture starts over when the window changes size.
*>
module snooker::gfx;
import opengl, std::collections::map, std::core::string::conv;

// lib/stb/stb_truetype.h; stbtt_fontinfo is 160 bytes and only ever handled by address.
alias FontInfo = char[256];
extern fn CInt stbtt_InitFont(void* info, char* data, CInt offset) @cname("stbtt_InitFont") @private;
extern fn float stbtt_scale(void* info, float pixels) @cname("stbtt_ScaleForMappingEmToPixels") @private;
extern fn CInt stbtt_find_glyph(void* info, CInt codepoint) @cname("stbtt_FindGlyphIndex") @private;
extern fn void stbtt_h_metrics(void* info, CInt glyph, CInt* advance, CInt* bearing) @cname("stbtt_GetGlyphHMetrics") @private;
extern fn CInt stbtt_kern(void* info, CInt glyph1, CInt glyph2) @cname("stbtt_GetGlyphKernAdvance") @private;
extern fn CInt stbtt_glyph_box(void* info, CInt glyph, CInt* x0, CInt* y0, CInt* x1, CInt* y1) @cname("stbtt_GetGlyphBox") @private;
extern fn void stbtt_bitmap_box(void* info, CInt glyph, float sx, float sy, CInt* x0, CInt* y0, CInt* x1, CInt* y1) @cname("stbtt_GetGlyphBitmapBox") @private;
extern fn void stbtt_make_bitmap(void* info, char* out, CInt w, CInt h, CInt stride, float sx, float sy, CInt glyph) @cname("stbtt_MakeGlyphBitmap") @private;

faultdef FONT_FAILED;

const int ATLAS_SIZE = 4096;

enum Align : char
{
	LEFT,
	CENTRE,
	RIGHT,
}

struct Glyph
{
	int index;
	float advance;      // pixels
	int xoff, yoff;     // of the bitmap from the pen on the baseline
	int w, h;           // 0: blank
	int ax, ay;         // place in the texture
}

struct Font
{
	ulong[32] info;     // stbtt_fontinfo; ulong for its alignment
	float em_scale;     // font units -> em
	float cap_height;   // em
	HashMap{ulong, Glyph} glyphs; // pixel size << 32 | codepoint
}

struct Fonts
{
	Font display;       // numbers, names and headings
	Font label;         // buttons
	Font text;
	int shelf_x, shelf_y, shelf_h; // where the next glyph goes
	float scale;        // the renderer's scale the glyphs were made for
}

const char[] BARLOW_CONDENSED = $embed("../../resources/fonts/BarlowCondensed-SemiBold.ttf");
const char[] BARLOW_SEMIBOLD = $embed("../../resources/fonts/Barlow-SemiBold.ttf");
const char[] BARLOW_MEDIUM = $embed("../../resources/fonts/Barlow-Medium.ttf");

fn void? Fonts.init(&self)
{
	*self = {};
	self.display.init(BARLOW_CONDENSED)!;
	self.label.init(BARLOW_SEMIBOLD)!;
	self.text.init(BARLOW_MEDIUM)!;
}

fn void Fonts.destroy(&self)
{
	self.display.glyphs.free();
	self.label.glyphs.free();
	self.text.glyphs.free();
}

<* Empties the texture. *>
fn void Fonts.reset(&self)
{
	self.display.glyphs.clear();
	self.label.glyphs.clear();
	self.text.glyphs.clear();
	self.shelf_x = self.shelf_y = self.shelf_h = 0;
}

fn void? Font.init(&self, char[] data)
{
	if (!stbtt_InitFont(&self.info, data.ptr, 0)) return FONT_FAILED~;
	self.em_scale = stbtt_scale(&self.info, 1);
	CInt x0, y0, x1, y1;
	stbtt_glyph_box(&self.info, stbtt_find_glyph(&self.info, 'H'), &x0, &y0, &x1, &y1);
	self.cap_height = y1 * self.em_scale;
	self.glyphs.init(mem);
}

fn Glyph Font.glyph(&self, Renderer* r, Fonts* fonts, uint codepoint, int pixels)
{
	ulong key = (ulong)pixels << 32 | codepoint;
	if (try g = self.glyphs.get(key)) return g;
	Glyph g;
	float s = stbtt_scale(&self.info, pixels);
	g.index = stbtt_find_glyph(&self.info, (CInt)codepoint);
	CInt advance, bearing;
	stbtt_h_metrics(&self.info, g.index, &advance, &bearing);
	g.advance = advance * s;
	CInt x0, y0, x1, y1;
	stbtt_bitmap_box(&self.info, g.index, s, s, &x0, &y0, &x1, &y1);
	int w = x1 - x0;
	int h = y1 - y0;
	if (w > 0 && h > 0 && w + 2 <= ATLAS_SIZE && h + 2 <= ATLAS_SIZE)
	{
		// An empty pixel all round, so that nothing of the neighbours shows at the edges.
		int bw = w + 2;
		int bh = h + 2;
		if (fonts.shelf_x + bw > ATLAS_SIZE)
		{
			fonts.shelf_y += fonts.shelf_h;
			fonts.shelf_x = fonts.shelf_h = 0;
		}
		if (fonts.shelf_y + bh > ATLAS_SIZE)
		{
			r.flush(); // what was drawn so far still needs the old contents
			fonts.reset();
		}
		char[] bitmap = mem::new_array(char, (sz)bw * bh);
		defer free(bitmap);
		stbtt_make_bitmap(&self.info, &bitmap[bw + 1], w, h, bw, s, s, g.index);
		gl::bindTexture(GL_TEXTURE_2D, r.atlas);
		gl::pixelStorei(GL_UNPACK_ALIGNMENT, 1);
		gl::texSubImage2D(GL_TEXTURE_2D, 0, fonts.shelf_x, fonts.shelf_y, bw, bh, GL_RED, GL_UNSIGNED_BYTE, bitmap.ptr);
		g.xoff = x0 - 1;
		g.yoff = y0 - 1;
		g.w = bw;
		g.h = bh;
		g.ax = fonts.shelf_x;
		g.ay = fonts.shelf_y;
		fonts.shelf_x += bw;
		fonts.shelf_h = max(fonts.shelf_h, bh);
	}
	self.glyphs[key] = g;
	return g;
}

<* Decodes the character at s[*i] and moves i behind it; a broken byte becomes U+FFFD. *>
fn uint next_char(String s, sz* i)
{
	sz size = s.len - *i;
	Char32? c = conv::utf8_to_char32(&s[*i], &size);
	if (catch c)
	{
		*i += 1;
		return 0xFFFD;
	}
	*i += size;
	return (uint)c;
}

<* The width of a line of text in layout units; tracking is extra space between the letters. *>
fn float Font.width(&self, String s, float size, float tracking = 0)
{
	float units = 0;
	int count = 0;
	CInt prev = 0;
	for (sz i = 0; i < s.len;)
	{
		CInt g = stbtt_find_glyph(&self.info, (CInt)next_char(s, &i));
		CInt advance, bearing;
		stbtt_h_metrics(&self.info, g, &advance, &bearing);
		units += advance;
		if (count) units += stbtt_kern(&self.info, prev, g);
		prev = g;
		count++;
	}
	return units * self.em_scale * size + (count > 1 ? (float)(count - 1) * tracking : 0);
}

<* The largest size up to size at which the text is no wider than width. *>
fn float Font.fit(&self, String s, float size, float width)
{
	float w = self.width(s, size);
	return w > width ? size * width / w : size;
}

<*
 Draws a line of text. x is its left edge, centre or right edge according to align; y is the middle of the capital
 letters, so text set at the middle of a button looks centred. Returns the width.
*>
fn float Renderer.text(&self, Fonts* fonts, Font* font, String s, float x, float y, float size, Color c, Align align = LEFT, float tracking = 0)
{
	if (fonts.scale != self.scale)
	{
		fonts.reset();
		fonts.scale = self.scale;
	}
	float width = font.width(s, size, tracking);
	if (align == CENTRE) x -= width * 0.5f;
	if (align == RIGHT) x -= width;
	int pixels = max((int)(size * self.scale + 0.5f), 1);
	float pen = self.ox + x * self.scale;
	int baseline = (int)(self.oy + y * self.scale + font.cap_height * pixels * 0.5f + 0.5f);
	float kern_scale = font.em_scale * pixels;
	int prev = 0;
	bool first = true;
	for (sz i = 0; i < s.len;)
	{
		Glyph g = font.glyph(self, fonts, next_char(s, &i), pixels);
		if (!first) pen += stbtt_kern(&font.info, prev, g.index) * kern_scale + tracking * self.scale;
		first = false;
		prev = g.index;
		if (g.w > 0)
		{
			float inv = 1.0f / ATLAS_SIZE;
			Rect p = { (float)(int)(pen + 0.5f) + g.xoff, (float)(baseline + g.yoff), g.w, g.h };
			Rect uv = { g.ax * inv, g.ay * inv, g.w * inv, g.h * inv };
			self.quad(GLYPH, p, uv, {}, c, c);
		}
		pen += g.advance;
	}
	return width;
}
