module snooker::gfx;
import std::math;

struct Rect
{
	float x, y, w, h;
}

fn float Rect.right(self) => self.x + self.w;
fn float Rect.bottom(self) => self.y + self.h;
fn float Rect.cx(self) => self.x + self.w * 0.5f;
fn float Rect.cy(self) => self.y + self.h * 0.5f;
fn Rect Rect.grow(self, float d) => { self.x - d, self.y - d, self.w + 2 * d, self.h + 2 * d };
fn bool Rect.contains(self, float px, float py)
{
	return px >= self.x && py >= self.y && px < self.right() && py < self.bottom();
}

struct Color
{
	char r, g, b, a;
}

<* 0xRRGGBB *>
macro Color hex(uint $rgb, int $a = 255) @const => (Color){ (char)($rgb >> 16), (char)(($rgb >> 8) & 0xff), (char)($rgb & 0xff), (char)$a };

fn uint Color.pack(self) => (uint)self.r | (uint)self.g << 8 | (uint)self.b << 16 | (uint)self.a << 24;
fn Color Color.fade(self, float f) => { self.r, self.g, self.b, (char)math::clamp((float)self.a * f, 0.0f, 255.0f) };

fn Color Color.mix(self, Color o, float t)
{
	t = math::clamp(t, 0.0f, 1.0f);
	return {
		(char)((float)self.r + ((float)o.r - (float)self.r) * t),
		(char)((float)self.g + ((float)o.g - (float)self.g) * t),
		(char)((float)self.b + ((float)o.b - (float)self.b) * t),
		(char)((float)self.a + ((float)o.a - (float)self.a) * t),
	};
}
