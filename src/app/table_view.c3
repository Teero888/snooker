<* The table with its balls, drawn to scale from the measurements in the rulebook (Section 1, Rule 1). *>
module snooker::app;
import snooker::gfx, snooker::rules;

// Millimetres from the centre spot; x towards the top cushion (right), y towards the yellow side (down).
const float TOP_CUSHION = 3569 / 2.0f;
const float BAULK_LINE = -TOP_CUSHION + 737;
const float D_RADIUS = 292;
const float PINK_SPOT = TOP_CUSHION / 2;
const float BLACK_SPOT = TOP_CUSHION - 324;
// The spots are to scale. The balls are drawn half as large again, or they would be hard to see across a room.
const float BALL_MM = 52.5f * 1.5f;

struct TableView
{
	Rect area;
	float mm;      // layout units per millimetre
}

fn TableView table_view(float x, float y, float width)
{
	float mm = width / gfx::TABLE_MM_W;
	return { { x, y, width, gfx::TABLE_MM_H * mm }, mm };
}

fn float TableView.x(&self, float mm) => self.area.cx() + mm * self.mm;
fn float TableView.y(&self, float mm) => self.area.cy() + mm * self.mm;

fn float[2] spot(Ball ball)
{
	switch (ball)
	{
		case YELLOW: return { BAULK_LINE, D_RADIUS };  // right of the D seen from the baulk end
		case GREEN: return { BAULK_LINE, -D_RADIUS };
		case BROWN: return { BAULK_LINE, 0 };
		case BLUE: return { 0, 0 };
		case PINK: return { PINK_SPOT, 0 };
		case BLACK: return { BLACK_SPOT, 0 };
		case RED: return { PINK_SPOT + BALL_MM, 0 };    // the apex, as close to the pink as possible
		case NONE: return { BAULK_LINE - 130, 120 };    // the cue ball, anywhere in the D
	}
}

fn void Ui.table_ball(&self, TableView* t, float x_mm, float y_mm, Ball ball)
{
	float r = BALL_MM * 0.5f * t.mm;
	float x = t.x(x_mm);
	float y = t.y(y_mm);
	self.draw.glow({ x - r * 0.75f, y - r * 0.55f, r * 2, r * 2 }, r, r * 0.8f, gfx::hex(0x000000, 170));
	self.draw.ball(x, y, r, ball_color(ball));
}

<* The table with the balls that are on it: reds in the triangle, filled from the apex; colours on their spots. *>
fn void Ui.table(&self, TableView* t, int reds, Ball lowest_colour, bool cue_ball)
{
	Rect a = t.area;
	self.draw.glow({ a.x + 4, a.y + 14, a.w - 8, a.h - 8 }, 30, 34, gfx::hex(0x000000, 210));
	self.draw.table(a);
	float row_mm = BALL_MM * 0.8660254f;
	float[2] apex = spot(RED);
	int left = reds;
	for (int row = 0; left > 0; row++)
	{
		for (int i = 0; i <= row && left > 0; i++, left--)
		{
			self.table_ball(t, apex[0] + (float)row * row_mm, ((float)i - (float)row * 0.5f) * BALL_MM, RED);
		}
	}
	for (int v = lowest_colour.value(); v <= Ball.BLACK.value(); v++)
	{
		Ball ball = rules::ball_of(v);
		float[2] s = spot(ball);
		self.table_ball(t, s[0], s[1], ball);
	}
	if (cue_ball)
	{
		float[2] s = spot(NONE);
		self.table_ball(t, s[0], s[1], NONE);
	}
}

<* Names and values beside the balls of the starting position. *>
fn void Ui.table_labels(&self, TableView* t, int reds) => @pool()
{
	float size = 25;
	float gap = BALL_MM * 0.5f * t.mm + 12;
	for (int v = Ball.YELLOW.value(); v <= Ball.BLUE.value(); v++)
	{
		Ball ball = rules::ball_of(v);
		float[2] s = spot(ball);
		self.table_label(string::tformat("%s", ball.label), string::tformat("%d", v), t.x(s[0]) + gap, t.y(s[1]), size, LEFT);
	}
	float[2] pink = spot(PINK);
	self.table_label("Pink", "6", t.x(pink[0]) - gap, t.y(0), size, RIGHT);
	float[2] black = spot(BLACK);
	self.table_label("Black", "7", t.x(black[0]), t.y(0) + gap + 14, size, CENTRE);
	int rows = 0;
	for (int n = reds; n > 0; n -= rows) rows++;
	float half_height = (float)rows * BALL_MM * 0.5f;
	float middle = spot(RED)[0] + (float)(rows - 1) * BALL_MM * 0.433f;
	self.table_label(string::tformat("%d reds", reds), "1 each", t.x(middle), t.y(half_height) + 26, size, CENTRE);
	float[2] cue = spot(NONE);
	float left = t.x(BAULK_LINE - D_RADIUS) - 14;
	self.text(&self.fonts.label, "Cue ball", left, t.y(cue[1]) - 14, size, IVORY, RIGHT);
	self.text(&self.fonts.text, "in the D", left, t.y(cue[1]) + 14, size, IVORY.fade(0.75f), RIGHT);
}

<* A name with its points in gold. *>
fn void Ui.table_label(&self, String name, String points, float x, float y, float size, Align align)
{
	float w = self.fonts.label.width(name, size) + 8 + self.fonts.label.width(points, size);
	if (align == CENTRE) x -= w * 0.5f;
	if (align == RIGHT) x -= w;
	float name_w = self.text(&self.fonts.label, name, x, y, size, IVORY);
	self.text(&self.fonts.label, points, x + name_w + 8, y, size, GOLD);
}
