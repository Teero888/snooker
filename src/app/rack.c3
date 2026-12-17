<*
 The start of a frame: the screen is the table, with the balls where they have to be.

 Drawn to scale from the measurements in the rulebook (Section 1, Rule 1). Only the balls are half as large again, or
 they would be hard to see across a room.
*>
module snooker::app;
import snooker::gfx, snooker::rules, std::math @norecurse;

// Millimetres from the centre spot; x towards the top cushion (right), y towards the yellow side (down).
const float TABLE_X = 3569 / 2.0f;
const float TABLE_Y = 1778 / 2.0f;
const float BAULK_LINE = -TABLE_X + 737;
const float D_RADIUS = 292;
const float PINK_SPOT = TABLE_X / 2;
const float BLACK_SPOT = TABLE_X - 324;
const float BALL_MM = 52.5f * 1.5f;

// The table fills the page below the strip, its cushions included.
const float MM = 1865.2f / (2 * TABLE_X);
const float TABLE_CX = gfx::PAGE_W / 2;
const float TABLE_CY = (STRIP_H + gfx::PAGE_H) / 2;

fn float table_x(float mm) => TABLE_CX + mm * MM;
fn float table_y(float mm) => TABLE_CY + mm * MM;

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

fn void Ui.table(&self)
{
	self.draw.band(STRIP_H, gfx::PAGE_H - STRIP_H, CLOTH_DARK);
	Rect bed = { table_x(-TABLE_X), table_y(-TABLE_Y), 2 * TABLE_X * MM, 2 * TABLE_Y * MM };
	self.draw.rect(bed, CLOTH);
	// The cushions stand a little above the bed: their edge, and the shade of the upper and the left one
	self.draw.rect({ bed.x, bed.y, bed.w, 7 }, CLOTH_SHADE);
	self.draw.rect({ bed.x, bed.y, 7, bed.h }, CLOTH_SHADE);
	self.draw.outline(bed.grow(3), 0, 3, CUSHION_EDGE);
	for (int y = -1; y <= 1; y += 2)
	{
		for (int x = -1; x <= 1; x += 2)
		{
			self.draw.circle(table_x((float)x * (TABLE_X + 30)), table_y((float)y * (TABLE_Y + 30)), 78 * MM, POCKET);
		}
		self.draw.circle(table_x(0), table_y((float)y * (TABLE_Y + 62)), 64 * MM, POCKET);
	}
	// The pockets end where the page does.
	self.draw.band(gfx::PAGE_H, gfx::PAGE_H, PAGE);
	float x = table_x(BAULK_LINE);
	self.draw.rect({ x - 1.5f, table_y(-TABLE_Y), 3, 2 * TABLE_Y * MM }, TABLE_LINE);
	float r = D_RADIUS * MM + 1.5f;
	Rect whole = { x - r, TABLE_CY - r, 2 * r, 2 * r };
	self.draw.rounded_part(whole, { whole.x - 1, whole.y - 1, r + 1, 2 * r + 2 }, r, TABLE_LINE, 3 * self.draw.scale);
}

fn void Ui.starting_position(&self, int reds)
{
	const float R = BALL_MM * 0.5f * MM;
	float row_mm = BALL_MM * 0.8660254f;
	float[2] apex = spot(RED);
	int left = reds;
	int rows = 0;
	for (; left > 0; rows++)
	{
		for (int i = 0; i <= rows && left > 0; i++, left--)
		{
			self.ball(table_x(apex[0] + (float)rows * row_mm), table_y(((float)i - (float)rows * 0.5f) * BALL_MM), R, RED);
		}
	}
	for (int v = Ball.NONE.value(); v <= Ball.BLACK.value(); v++)
	{
		Ball ball = rules::ball_of(v);
		if (ball == RED) continue;
		float[2] s = spot(ball);
		float x = table_x(s[0]);
		float y = table_y(s[1]);
		self.ball(x, y, R, ball);
		String points = string::tformat("%d", v);
		switch (ball)
		{
			case NONE:
				float edge = table_x(BAULK_LINE - D_RADIUS) - 20;
				self.bold(tr(CUE_BALL), edge, y - 20, 34, TEXT, RIGHT);
				self.medium(tr(IN_THE_D), edge, y + 22, 34, TEXT_2_CLOTH, RIGHT);
			case PINK: self.ball_label(ball_name(ball), points, x - 36, y, RIGHT);
			case BLACK: self.ball_label(ball_name(ball), points, x + 16, y + 52, CENTRE); // clear of the reds
			default: self.ball_label(ball_name(ball), points, x + 36, y, LEFT);
		}
	}
	float middle = apex[0] + (float)(rows - 1) * row_mm * 0.5f;
	self.ball_label(say(N_REDS, reds), tr(ONE_EACH), table_x(middle), table_y((float)rows * BALL_MM * 0.5f) + 36, CENTRE);
}

<* The name of a ball and its points. *>
fn void Ui.ball_label(&self, String name, String points, float x, float y, Align align)
{
	const float SIZE = 34;
	float gap = self.fonts.bold.width(" ", SIZE);
	float w1 = self.fonts.bold.width(name, SIZE);
	float w2 = self.fonts.medium.width(points, SIZE);
	if (align == CENTRE) x -= (w1 + gap + w2) * 0.5f;
	if (align == RIGHT) x -= w1 + gap + w2;
	self.bold(name, x, y, SIZE, TEXT);
	self.medium(points, x + w1 + gap, y, SIZE, TEXT_2_CLOTH);
}

fn void App.rack_screen(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	ui.table();
	self.strip(); // after the table: it cuts off the pockets
	ui.starting_position(s.reds);

	ui.bold(say(TO_BREAK_OFF, self.name(s.striker)), TABLE_CX, 264, 80, TEXT, CENTRE, 1040);
	ui.medium(string::tformat("%s  %d – %d  %s", self.name(0), s.frames[0], s.frames[1], self.name(1)), TABLE_CX, 360, 44, TEXT_2_CLOTH, CENTRE, 1040);
	if (ui.button(Id.BREAK_OFF, { 680, 800, 560, 136 }, tr(BREAK_OFF), 56, PRIMARY, key: gfx::KEY_ENTER)) self.play({ .kind = START });
	if (self.match.can_undo() && ui.button(Id.UNDO, { 1530, 904, 294, 112 }, tr(UNDO), 38, ON_CLOTH, self.undo_text(), 26, key: 'Z')) self.undo();
}
