<* The screens during a match: the table set up for a frame, and the scoreboard. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match, std::math @norecurse;

const float MARGIN = 32;

fn void App.header(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	String frame = string::tformat("Frame %d", s.frame);
	String of;
	switch (s.config.best_of)
	{
		case 0: of = "open end";
		case 1: of = "single frame";
		default: of = string::tformat("best of %d", s.config.best_of);
	}
	float w1 = ui.fonts.display.width(frame, 46);
	float w2 = ui.fonts.text.width(of, 30);
	float x = gfx::PAGE_W * 0.5f - (w1 + 18 + w2) * 0.5f;
	ui.text(&ui.fonts.display, frame, x, 46, 46, IVORY);
	ui.text(&ui.fonts.text, of, x + w1 + 18, 48, 30, MUTED);
	if (self.save_failed) ui.text(&ui.fonts.text, "The match cannot be saved", MARGIN, 46, 26, WARNING);
	if (ui.button(ID_MENU, { gfx::PAGE_W - MARGIN - 170, 16, 170, 60 }, "Menu", size: 30)) self.open_dialog(MENU);
}

fn void App.undo_buttons(&self, Rect r)
{
	Ui* ui = &self.ui;
	bool redo = self.match.can_redo();
	Rect u = r;
	if (redo) u.w = r.w * 0.62f;
	if (ui.button(ID_UNDO, u, "Undo", enabled: self.match.can_undo())) self.undo();
	if (redo && ui.button(ID_REDO, { u.right() + 14, r.y, r.w - u.w - 14, r.h }, "Redo", size: 28)) self.redo();
}

// ---------------------------------------------------------------------------------------------
// Before the break-off

fn void App.rack_screen(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	self.header();

	String breaker = self.name(s.striker);
	ui.text(&ui.fonts.display, string::tformat("%s to break off", breaker), gfx::PAGE_W * 0.5f, 118, 62, IVORY, CENTRE);
	TableView t = table_view(260, 168, 1400);
	ui.table(&t, s.reds, YELLOW, true);
	ui.table_labels(&t, s.reds);

	for (int i = 0; i < 2; i++)
	{
		float x = i == 0 ? MARGIN + 99 : gfx::PAGE_W - MARGIN - 99;
		ui.text(&ui.fonts.label, self.name(i), x, 440, ui.fonts.label.fit(self.name(i), 34, 196), IVORY, CENTRE);
		ui.text(&ui.fonts.display, string::tformat("%d", s.frames[i]), x, 540, 150, IVORY, CENTRE);
		ui.caption(s.frames[i] == 1 ? "FRAME" : "FRAMES", x, 626, CENTRE);
	}

	if (self.match.can_undo()) self.undo_buttons({ MARGIN, 952, 290, 96 });
	if (ui.button(ID_BREAK_OFF, { 660, 944, 600, 108 }, "Break off", GO, size: 46)) self.play({ .kind = START });
}

// ---------------------------------------------------------------------------------------------
// The scoreboard

fn void App.game_screen(&self)
{
	State* s = &self.match.now;
	self.header();
	self.player_panel(0, { MARGIN, 92, 420, 649 });
	self.player_panel(1, { gfx::PAGE_W - MARGIN - 420, 92, 420, 649 });

	TableView t = table_view(476, 92, 968);
	bool black_only = s.phase == DRAWING_LOTS;
	self.ui.table(&t, s.reds, black_only ? Ball.BLACK : self.lowest_on_table(), false);
	self.break_strip({ 476, 629, 968, 112 });
	self.prompt(778);
	self.controls(816);
}

<* The lowest colour still on the table (all of them as long as there are reds or a colour follows one). *>
fn Ball App.lowest_on_table(&self)
{
	State* s = &self.match.now;
	if (s.on != SEQUENCE) return YELLOW;
	// Once the black is potted and the frame over, the table is empty.
	bool cleared = (s.phase == FRAME_OVER || s.phase == MATCH_OVER) && s.pot_count > 0
		&& s.pots[s.pot_count - 1].ball == BLACK && s.next == BLACK;
	return cleared ? Ball.NONE : s.next;
}

fn void App.player_panel(&self, int player, Rect r)
{
	Ui* ui = &self.ui;
	Fonts* f = &ui.fonts;
	State* s = &self.match.now;
	float lit = self.at_table[player];
	if (lit > 0) ui.draw.glow(r, 26, 34, GOLD.fade(0.30f * lit));
	ui.draw.rounded_graded(r, 24, PANEL_TOP.mix(ACTIVE_TOP, lit), PANEL_BOTTOM.mix(ACTIVE_BOTTOM, lit));
	ui.draw.outline(r, 24, 1.5f + 2.5f * lit, PANEL_LINE.mix(GOLD, lit));

	String name = self.name(player);
	ui.text(&f.display, name, r.cx(), r.y + 60, f.display.fit(name, 72, r.w - 48), MUTED.mix(IVORY, 0.45f + 0.55f * lit), CENTRE);
	if (lit > 0.02f)
	{
		float w = f.label.width("AT THE TABLE", 22, 2);
		float x = r.cx() - (w + 34) * 0.5f;
		ui.draw.ball(x + 12, r.y + 124, 12, CUE_BALL.fade(lit));
		ui.caption("AT THE TABLE", x + 34, r.y + 124, LEFT, GOLD.fade(lit));
	}

	int shown = (int)(self.shown_score[player] + 0.5f);
	ui.text(&f.display, string::tformat("%d", shown), r.cx(), r.y + 272, 296, IVORY.mix(MUTED, 0.35f * (1 - lit)), CENTRE);

	// How the frame stands
	int lead = s.score[player] - s.score[1 - player];
	int snookers = s.snookers_needed(player);
	String standing = "";
	Color c = MUTED;
	if (snookers > 0)
	{
		standing = string::tformat(snookers == 1 ? "needs %d snooker" : "needs %d snookers", snookers);
		c = WARNING;
	}
	else if (lead > 0)
	{
		standing = string::tformat("%d ahead", lead);
	}
	else if (lead < 0)
	{
		standing = string::tformat("%d behind", -lead);
	}
	ui.text(&f.label, standing, r.cx(), r.y + 418, 32, c, CENTRE);

	ui.draw.rect({ r.x + 32, r.y + 462, r.w - 64, 1.5f }, IVORY.fade(0.12f));
	float half = r.w * 0.25f;
	ui.text(&f.display, string::tformat("%d", s.frames[player]), r.cx() - half, r.y + 534, 96, IVORY, CENTRE);
	ui.caption(s.frames[player] == 1 ? "FRAME" : "FRAMES", r.cx() - half, r.y + 600, CENTRE);
	ui.text(&f.display, string::tformat("%d", s.best_break[player]), r.cx() + half, r.y + 534, 96, IVORY, CENTRE);
	ui.caption("BEST BREAK", r.cx() + half, r.y + 600, CENTRE);
}

<* The current break ball by ball, and what is left on the table. *>
fn void App.break_strip(&self, Rect r)
{
	Ui* ui = &self.ui;
	Fonts* f = &ui.fonts;
	State* s = &self.match.now;
	ui.draw.rounded_graded(r, 20, PANEL_TOP, PANEL_BOTTOM);
	ui.draw.outline(r, 20, 1.5f, PANEL_LINE);

	ui.text(&f.display, string::tformat("%d", s.break_points), r.x + 90, r.y + 44, 72, s.break_points ? GOLD : FAINT, CENTRE);
	ui.caption("BREAK", r.x + 90, r.y + 91, CENTRE, size: 20);

	float right = r.right() - 180;
	if (s.can_claim())
	{
		right = r.right() - 236;
		if (ui.button(ID_CLAIM, { right + 12, r.y + 12, 212, r.h - 24 }, "Claim frame", GO, size: 28)) self.play({ .kind = CLAIM });
	}
	else
	{
		ui.text(&f.display, string::tformat("%d", s.remaining()), r.right() - 90, r.y + 44, 72, IVORY, CENTRE);
		ui.caption("LEFT", r.right() - 90, r.y + 91, CENTRE, size: 20);
	}

	float x0 = r.x + 180;
	ui.draw.rect({ x0, r.y + 18, 1.5f, r.h - 36 }, IVORY.fade(0.12f));
	ui.draw.rect({ right, r.y + 18, 1.5f, r.h - 36 }, IVORY.fade(0.12f));
	float width = right - x0 - 28;
	int count = s.pot_count;
	if (count == 0) return;
	// One row of large balls, two rows of smaller ones for long breaks
	float step = 46;
	int rows = 1;
	if ((float)count * step > width)
	{
		rows = 2;
		step = min(46.0f, width / (float)((count + 1) / 2));
	}
	int per_row = (count + rows - 1) / rows;
	float radius = min(step * 0.43f, 19.0f);
	for (int i = 0; i < count; i++)
	{
		float x = x0 + 14 + step * ((float)(i % per_row) + 0.5f);
		float y = r.cy() + (rows == 1 ? 0 : (i / per_row == 0 ? -24.0f : 24.0f));
		float size = i == count - 1 ? radius * self.pot_pop : radius;
		if (size < 1) continue;
		ui.draw.ball(x, y, size, ball_color(s.pots[i].ball));
		// A free ball counted for less than its own value.
		if (s.pots[i].points != (char)s.pots[i].ball.value()) ui.draw.ring(x, y, size + 3, 2, IVORY);
	}
}

<* Who plays what, and on the right what happened last. *>
fn void App.prompt(&self, float y)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	if (s.phase == PLAYING)
	{
		String name = self.name(s.striker);
		String text;
		Color c = IVORY;
		if (s.free_ball)
		{
			text = string::tformat("%s has a free ball: any ball counts as the %s", name, s.on == RED ? "red" : s.next.label.to_lower_tcopy());
			c = GOLD;
		}
		else if (s.misses > 0)
		{
			text = string::tformat("%s plays again, %s", name, s.misses == 1 ? "1 miss so far" : string::tformat("%d misses in a row: warning", s.misses));
			c = s.miss_warning() ? WARNING : IVORY;
		}
		else if (s.respotted)
		{
			text = string::tformat("%s on the re-spotted black: the next pot or foul decides", name);
		}
		else
		{
			switch (s.on)
			{
				case RED: text = string::tformat("%s is on a red", name);
				case COLOUR: text = string::tformat("%s is on any colour", name);
				case SEQUENCE: text = string::tformat("%s is on the %s", name, s.next.label.to_lower_tcopy());
			}
		}
		ui.text(&ui.fonts.label, text, MARGIN + 4, y, 34, c);
	}
	String message = self.message.str_view();
	ui.text(&ui.fonts.text, message, gfx::PAGE_W - MARGIN - 4, y, ui.fonts.text.fit(message, 28, 760), MUTED, RIGHT);
}

fn void App.controls(&self, float y)
{
	Ui* ui = &self.ui;
	const float BALL_W = 150;
	const float BALL_GAP = 14;
	float h = gfx::PAGE_H - 28 - y;
	for (int v = 1; v <= 7; v++)
	{
		self.ball_button(rules::ball_of(v), { MARGIN + (float)(v - 1) * (BALL_W + BALL_GAP), y, BALL_W, h });
	}
	float x = MARGIN + 7 * (BALL_W + BALL_GAP) + 14;
	float w = gfx::PAGE_W - MARGIN - x;
	float half = (w - 16) * 0.5f;
	float row = (h - 16) * 0.5f;
	if (ui.button(ID_END_TURN, { x, y, half, h }, "End of turn", GO, "miss or safety", size: 44)) self.play({ .kind = END_TURN });
	if (ui.button(ID_FOUL, { x + half + 16, y, half, row }, "Foul", STOP, size: 44)) self.open_foul();
	self.undo_buttons({ x + half + 16, y + row + 16, half, row });
}

<* A ball to click when it is potted. Balls that are not on are switched off. *>
fn void App.ball_button(&self, Ball ball, Rect r)
{
	Ui* ui = &self.ui;
	Fonts* f = &ui.fonts;
	State* s = &self.match.now;
	int id = ID_POT + ball.value();
	bool on = s.can_pot(ball);
	bool more = ball == RED && s.can_add_red();
	// After a red, only the lower part of its card works: for another red that fell in the same stroke.
	if (ui.clicked(id, r, on)) self.play({ .kind = POT, .ball = ball });
	Rect b = r;
	if (on)
	{
		b = ui.face(id, r, ACTIVE_TOP, ACTIVE_BOTTOM, 20);
		ui.draw.outline(b, 20, 2.5f, GOLD.fade(0.55f + 0.45f * ui.hover[id]));
	}
	else
	{
		ui.draw.rounded(r, 20, PANEL_BOTTOM);
		ui.draw.outline(r, 20, 1.5f, PANEL_LINE);
	}
	float radius = 56 + 2.5f * ui.hover[id];
	float cy = b.y + 82;
	if (on) ui.draw.glow({ b.cx() - radius + 4, cy - radius + 14, 2 * radius - 8, 2 * radius - 6 }, radius, 16, SHADOW);
	ui.draw.ball(b.cx(), cy, radius, ball_color(ball), on ? 0.0f : 0.82f);
	if (ball == RED && !more)
	{
		ui.text(&f.display, string::tformat("%d", s.reds), b.cx(), cy, 58, on ? IVORY : FAINT, CENTRE);
	}
	if (more)
	{
		Rect c = { r.x + 8, r.bottom() - 78, r.w - 16, 70 };
		if (ui.button(ID_EXTRA_RED, c, "+1 red", sub: "same stroke", size: 27)) self.play({ .kind = EXTRA_RED });
		return;
	}
	ui.text(&f.label, ball.label, b.cx(), b.bottom() - 62, 28, on ? IVORY : FAINT, CENTRE);
	int points = on ? s.pot_value(ball) : ball.value();
	ui.text(&f.display, string::tformat("+%d", points), b.cx(), b.bottom() - 27, 34, on ? GOLD : FAINT, CENTRE);
}
