<*
 The start of a frame: the screen is the table, with the balls where they have to be.

 Drawn to scale from the measurements in the rulebook (Section 1, Rule 1). Only the balls are half as large again, or
 they would be hard to see across a room, and the pockets a little larger, so that such a ball would still fall in.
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

// Behind the edge of the bed: the cushion, then the wood.
const float CUSHION = 50;
const float FRAME = 124;

// A cushion ends this far from the corner or from the middle of the long side, and curves away into the pocket.
const float CORNER_END = 19;
const float CORNER_CURVE = 100;
const float MIDDLE_END = 52;
const float MIDDLE_CURVE = 60;

// The holes: how far their centres are behind the edge of the bed, and their size
const float CORNER_HOLE = 35;
const float CORNER_HOLE_R = 68;
const float MIDDLE_HOLE = 54;
const float MIDDLE_HOLE_R = 54;

// The table fills the height of the page below the strip.
const float MM = (gfx::PAGE_H - STRIP_H) / (2 * (TABLE_Y + FRAME));
const float TABLE_CX = gfx::PAGE_W / 2;
const float TABLE_CY = (STRIP_H + gfx::PAGE_H) / 2;

fn float table_x(float mm) => TABLE_CX + mm * MM;
fn float table_y(float mm) => TABLE_CY + mm * MM;

<* The rectangle between two points of the table, whichever comes first. *>
fn Rect table_rect(float x0, float y0, float x1, float y1)
{
	return { table_x(min(x0, x1)), table_y(min(y0, y1)), math::abs(x1 - x0) * MM, math::abs(y1 - y0) * MM };
}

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
	const float BACK_X = TABLE_X + CUSHION;
	const float BACK_Y = TABLE_Y + CUSHION;
	const float EDGE = 3 / MM;
	self.draw.rounded(table_rect(-TABLE_X - FRAME, -TABLE_Y - FRAME, TABLE_X + FRAME, TABLE_Y + FRAME), 60 * MM, WOOD);
	self.pockets(8, WOOD_DARK);
	self.draw.rect(table_rect(-BACK_X, -BACK_Y, BACK_X, BACK_Y).grow(2), WOOD_DARK);
	self.draw.rect(table_rect(-BACK_X, -BACK_Y, BACK_X, BACK_Y), CLOTH);
	// The cushions stand a little above the bed: the shade of the upper and the left one
	self.cushions(-1, CLOTH_SHADE, shift: 7);
	self.pockets(0, POCKET);

	float x = table_x(BAULK_LINE);
	self.draw.rect({ x - 1.5f, table_y(-TABLE_Y), 3, 2 * TABLE_Y * MM }, TABLE_LINE);
	float r = D_RADIUS * MM + 1.5f;
	Rect whole = { x - r, TABLE_CY - r, 2 * r, 2 * r };
	self.draw.rounded_part(whole, { whole.x - 1, whole.y - 1, r + 1, 2 * r + 2 }, r, TABLE_LINE, 3 * self.draw.scale);

	for (int side = -1; side <= 1; side += 2)
	{
		self.cushions(side, CUSHION_EDGE);
		self.cushions(side, CLOTH_DARK, EDGE);
	}
}

<* The six holes, each larger by a margin in millimetres. *>
fn void Ui.pockets(&self, float margin, Color c)
{
	for (int y = -1; y <= 1; y += 2)
	{
		for (int x = -1; x <= 1; x += 2)
		{
			self.draw.circle(table_x((float)x * (TABLE_X + CORNER_HOLE)), table_y((float)y * (TABLE_Y + CORNER_HOLE)), (CORNER_HOLE_R + margin) * MM, c);
		}
		self.draw.circle(table_x(0), table_y((float)y * (TABLE_Y + MIDDLE_HOLE)), (MIDDLE_HOLE_R + margin) * MM, c);
	}
}

<*
 The two cushions of the upper long side and the one of the left short side (-1), or of the lower and the right one (1).
 Each is part of a rounded rectangle that goes on behind the wood.
 @param inset : "how far their edge is moved back, in millimetres"
 @param shift : "how far they are moved to the lower right, on the page"
*>
fn void Ui.cushions(&self, int side, Color c, float inset = 0, float shift = 0)
{
	const float FRONT = 3; // room for the smooth edge
	const float HALF = TABLE_X / 2;
	float s = side;
	float x = TABLE_X + inset;
	float y = TABLE_Y + inset;
	float corner_x = TABLE_X - CORNER_END - inset;
	float corner_y = TABLE_Y - CORNER_END - inset;
	float corner = CORNER_CURVE - inset;
	float middle = MIDDLE_CURVE - inset;
	for (int i = -1; i <= 1; i += 2)
	{
		float h = i;
		// The half at the corner, then the half at the middle pocket
		self.cushion(table_rect(h * corner_x, s * y, 0, s * (y + 2 * corner)), table_rect(h * TABLE_X, s * (TABLE_Y - FRONT), h * HALF, s * (TABLE_Y + CUSHION)), corner, c, shift);
		self.cushion(table_rect(h * (MIDDLE_END + inset), s * y, h * TABLE_X, s * (y + 2 * middle)), table_rect(0, s * (TABLE_Y - FRONT), h * HALF, s * (TABLE_Y + CUSHION)), middle, c, shift);
	}
	self.cushion(table_rect(s * x, -corner_y, s * (x + 2 * corner), corner_y), table_rect(s * (TABLE_X - FRONT), -TABLE_Y, s * (TABLE_X + CUSHION), TABLE_Y), corner, c, shift);
}

fn void Ui.cushion(&self, Rect block, Rect part, float radius, Color c, float shift)
{
	self.draw.rounded_part({ block.x + shift, block.y + shift, block.w, block.h }, { part.x + shift, part.y + shift, part.w, part.h }, radius * MM, c);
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
	self.strip();
	ui.starting_position(s.reds);

	ui.bold(say(TO_BREAK_OFF, self.name(s.striker)), TABLE_CX, 264, 80, TEXT, CENTRE, 1040);
	ui.medium(string::tformat("%s  %d – %d  %s", self.name(0), s.frames[0], s.frames[1], self.name(1)), TABLE_CX, 360, 44, TEXT_2_CLOTH, CENTRE, 1040);
	if (ui.button(Id.BREAK_OFF, { 680, 800, 560, 136 }, tr(BREAK_OFF), 56, PRIMARY, key: gfx::KEY_ENTER)) self.play({ .kind = START });
	if (self.match.can_undo() && ui.button(Id.UNDO, { 1498, 876, 294, 112 }, tr(UNDO), 38, ON_CLOTH, self.undo_text(), 26, key: 'Z')) self.undo();
}
