<* The desk while a frame is played: the break, the balls to click when they are potted, and what else can happen. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match, std::math @norecurse;

const float SHELF_Y = 816;
const float CELL_W = 156;
const float CELL_H = 224;

fn void App.play_desk(&self)
{
	self.break_band();
	self.prompt();
	self.ball_shelf();

	Ui* ui = &self.ui;
	// Both end the turn; which of them it was is for the statistics.
	if (ui.button(Id.MISSED, { RIGHT_X, 768, HALF_W, 136 }, tr(POT_MISSED), 44, PRIMARY, tr(END_OF_TURN), 28, key: gfx::KEY_ENTER) && self.not_twice(Id.MISSED))
	{
		self.play({ .kind = MISSED });
		return;
	}
	if (ui.button(Id.SAFETY, { HALF_X, 768, HALF_W, 136 }, tr(SAFETY), 44, PLAIN, tr(END_OF_TURN), 28, key: 'S') && self.not_twice(Id.MISSED))
	{
		self.play({ .kind = SAFETY });
		return;
	}
	if (ui.button(Id.FOUL, { RIGHT_X, 920, HALF_W, 120 }, tr(FOUL), 44, STOP, key: 'F'))
	{
		self.open_foul();
		return;
	}
	self.undo_button();
}

<* Always in the same place, and says what it takes back. *>
fn void App.undo_button(&self)
{
	if (self.ui.button(Id.UNDO, { HALF_X, 920, HALF_W, 120 }, tr(UNDO), 40, PLAIN, self.undo_text(), 26, self.match.can_undo(), 'Z')) self.undo();
}

<* The current break ball by ball, and what is left on the table. *>
fn void App.break_band(&self)
{
	const float Y = 676;
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	ui.draw.band(DESK_Y, 120, CLOTH);
	ui.draw.band(DESK_Y, 2, CLOTH_DARK);
	ui.medium(tr(BREAK), LEFT_X, label_y(Y, 88, 36), 36, TEXT_2_CLOTH);
	ui.bold(string::tformat("%d", s.break_points), 176, Y, 88, TEXT);

	if (s.can_claim())
	{
		if (ui.button(Id.CLAIM, { RIGHT_X, 628, RIGHT_W, 96 }, tr(CLAIM_FRAME), 38, ON_CLOTH, key: 'C')) self.play({ .kind = CLAIM });
	}
	else
	{
		ui.medium(tr(REMAINING), RIGHT_X, label_y(Y, 88, 36), 36, TEXT_2_CLOTH);
		ui.bold(string::tformat("%d", s.remaining()), RIGHT_END, Y, 88, TEXT, RIGHT);
		self.balls_left(1430, Y);
	}

	// One row of balls, two rows of smaller ones for long breaks
	const float X = 344;
	const float W = LEFT_END - X;
	int count = s.pot_count;
	if (count == 0) return;
	int rows = count > 15 ? 2 : 1;
	int per_row = (count + rows - 1) / rows;
	float step = rows == 1 ? 52.0f : min(46.0f, W / (float)per_row);
	float radius = rows == 1 ? 22 : 19;
	for (int i = 0; i < count; i++)
	{
		float x = X + step * ((float)(i % per_row) + 0.5f);
		float y = rows == 1 ? Y : (i < per_row ? 653.0f : 699.0f);
		float r = i == count - 1 ? radius * self.pot_pop : radius;
		if (r < 1) continue;
		ui.ball(x, y, r, s.pots[i].ball);
		// A free ball counted for less than its own value.
		if (s.pots[i].points != (char)s.pots[i].ball.value()) ui.draw.ring(x, y, r + 3, 2, TEXT);
	}
}

<* The balls that make up the points that remain: the reds, and the colours below them. *>
fn void App.balls_left(&self, float x, float y)
{
	const float R = 9;
	const float STEP = 20;
	State* s = &self.match.now;
	for (int i = 0; i < s.reds; i++) self.ui.draw.circle(x + (float)i * STEP, y - 13, R, BALL_COLORS[1].base);
	int first = s.on == SEQUENCE ? s.next.value() : 2;
	for (int v = first; v <= 7; v++) self.ui.draw.circle(x + (float)(v - first) * STEP, y + 13, R, BALL_COLORS[v].base);
}

<* What is on, and what has to be known about it. *>
fn void App.prompt(&self)
{
	const float Y = 780;
	State* s = &self.match.now;
	String text;
	switch (s.on)
	{
		case RED: text = say(IS_ON, ball_name(RED));
		case COLOUR: text = tr(ANY_COLOUR_IS_ON);
		case SEQUENCE: text = say(IS_ON, ball_name(s.next));
	}
	if (s.respotted) text = tr(RESPOTTED_IS_ON);
	if (s.free_ball) text = say(FREE_BALL_IS_ON, ball_in_text(s.on == RED ? Ball.RED : s.next));
	if (s.misses == 1) text = say(ONE_MISS, text);
	if (s.misses > 1) text = say(MISSES, s.misses);
	bool more = s.can_add_red();
	self.ui.bold(text, LEFT_X, Y, 38, s.miss_warning() ? WARNING : TEXT, width: more ? 540.0f : LEFT_END - LEFT_X);
	if (more) self.ui.medium(tr(PLUS_ONE_NOTE), LEFT_END, label_y(Y, 38, 30), 30, TEXT_2, RIGHT);
}

<* A ball to click when it is potted. Those that are not on cannot be clicked, those off the table are empty rings. *>
fn void App.ball_shelf(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	ui.draw.rounded({ LEFT_X, SHELF_Y, 7 * CELL_W, CELL_H }, RADIUS, FIELD);

	// The balls on are neighbours: one block that is only round outside.
	int first = 8;
	int last = 0;
	for (int v = 1; v <= 7; v++)
	{
		if (!s.can_pot(rules::ball_of(v))) continue;
		first = min(first, v);
		last = v;
	}
	Rect block = { LEFT_X + (float)(first - 1) * CELL_W, SHELF_Y, (float)(last - first + 1) * CELL_W, CELL_H };

	int potted;
	for (int v = 1; v <= 7; v++)
	{
		Ball ball = rules::ball_of(v);
		Rect r = { LEFT_X + (float)(v - 1) * CELL_W, SHELF_Y, CELL_W, CELL_H };
		float y = r.y + 86;
		bool on = s.can_pot(ball);
		bool more = ball == RED && s.can_add_red();
		bool gone = ball == RED ? s.reds == 0 : s.on == SEQUENCE && v < s.next.value();
		int id = Id.POT + v;
		if (ui.clicked(id, r, on, (char)('0' + v)) && self.not_twice(id)) potted = v;
		if (on)
		{
			ui.ground(id, block, r, CELL, CELL_HOVER, CELL_PRESSED);
			ui.numbered_ball(r.cx(), y, 62, ball, s.pot_value(ball), 64, true, CELL);
		}
		else if (gone)
		{
			ui.draw.ring(r.cx(), y, 44, 2, LINE);
		}
		else
		{
			ui.numbered_ball(r.cx(), y, 44, ball, more ? 0 : v, 44, false, FIELD);
		}
		if (more)
		{
			// Only this part works after a red: for another one that fell in the same stroke.
			if (ui.button(Id.EXTRA_RED, { r.x + 8, r.y + 140, r.w - 16, 76 }, tr(PLUS_ONE_RED), 34, key: '+')) self.play({ .kind = EXTRA_RED });
			continue;
		}
		String label = ball == RED ? say(s.reds == 1 ? Text.ONE_RED : Text.N_REDS, s.reds) : ball_name(ball);
		ui.bold(label, r.cx(), r.y + 190, 32, on ? TEXT : TEXT_OFF, CENTRE, r.w - 12);
	}
	if (potted) self.play({ .kind = POT, .ball = rules::ball_of(potted) });
}
