<* Everything that opens on top of the scoreboard. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match;

<* Darkens the screen and draws the card of a dialog. True when its close button was clicked. *>
fn bool App.dialog_card(&self, Rect r, String title, bool closable = true)
{
	Ui* ui = &self.ui;
	ui.draw.background({ 4, 8, 6, 190 }, { 4, 8, 6, 190 });
	ui.draw.glow({ r.x, r.y + 12, r.w, r.h }, 30, 40, gfx::hex(0x000000, 220));
	ui.draw.rounded_graded(r, 28, gfx::hex(0x1c2c25), gfx::hex(0x121d18));
	ui.draw.outline(r, 28, 2, GOLD.fade(0.45f));
	ui.text(&ui.fonts.display, title, r.x + 60, r.y + 60, 60, IVORY);
	if (closable && ui.button(ID_DIALOG_CLOSE, { r.right() - 190, r.y + 24, 162, 68 }, "Cancel", size: 28))
	{
		self.close_dialog();
		return true;
	}
	return false;
}

fn void App.menu_dialog(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	if (self.dialog_card({ 560, 170, 800, 740 }, "Menu")) return;
	const float X = 620;
	const float W = 680;
	bool playing = s.phase == PLAYING;
	if (ui.button(ID_MENU_CONCEDE, { X, 300, W, 100 }, "Concede the frame", enabled: playing)) self.open_dialog(CONCEDE);
	if (ui.button(ID_MENU_RERACK, { X, 416, W, 100 }, s.respotted ? "Stalemate: spot the black again" : "Stalemate: restart the frame", enabled: playing))
	{
		self.close_dialog();
		self.play({ .kind = RERACK });
	}
	if (ui.button(ID_MENU_NEW, { X, 532, W, 100 }, "New match"))
	{
		self.close_dialog();
		self.new_match();
	}
	if (ui.button(ID_MENU_FULLSCREEN, { X, 648, W, 100 }, self.window.fullscreen ? "Leave full screen" : "Full screen"))
	{
		self.close_dialog();
		self.window.set_fullscreen(!self.window.fullscreen);
	}
	if (ui.button(ID_MENU_QUIT, { X, 764, W, 100 }, "Close the scoreboard", sub: "the match goes on at the next start")) self.window.closing = true;
}

<* Back to the setup screen; the present match stays until the new one is started. *>
fn void App.new_match(&self)
{
	self.take_over_settings();
	self.lots = -1;
	self.screen = SETUP;
}

fn void App.concede_dialog(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	if (self.dialog_card({ 460, 290, 1000, 470 }, "Who concedes the frame?")) return;
	for (int i = 0; i < 2; i++)
	{
		String sub = string::tformat("%s wins frame %d", self.name(1 - i), s.frame);
		if (ui.button(ID_PLAYER + i, { 520 + (float)i * 450, 420, 430, 160 }, self.name(i), sub: sub, size: 44))
		{
			self.close_dialog();
			self.play({ .kind = CONCEDE, .player = (char)i });
		}
	}
	// Section 4, Rule 2(b)
	bool allowed = s.points_short(0) > 0 || s.points_short(1) > 0;
	String note = allowed ? "Undo takes it back." : "By the rules a frame is only conceded once a player needs penalty points.";
	ui.text(&ui.fonts.text, note, gfx::PAGE_W * 0.5f, 670, 28, allowed ? MUTED : WARNING, CENTRE);
}

// ---------------------------------------------------------------------------------------------
// Fouls

fn void App.open_foul(&self)
{
	self.foul = { .points = self.match.now.min_penalty() };
	self.open_dialog(FOUL);
}

fn void App.foul_dialog(&self)
{
	Ui* ui = &self.ui;
	Fonts* f = &ui.fonts;
	State* s = &self.match.now;
	FoulEntry* e = &self.foul;
	if (self.dialog_card({ 260, 60, 1400, 960 }, "Foul")) return;
	const float X = 320;
	const float W = 1280;
	int offender = e.out_of_turn ? s.opponent() : s.striker;
	int other = 1 - offender;

	ui.caption("WHO", X, 192);
	for (int i = 0; i < 2; i++)
	{
		int player = i == 0 ? s.striker : s.opponent();
		bool out_of_turn = i == 1;
		String label = string::tformat(i == 0 ? "%s, at the table" : "%s, out of turn", self.name(player));
		if (ui.choice(ID_OFFENDER + i, { X + (float)i * 648, 214, 632, 80 }, label, e.out_of_turn == out_of_turn, 30)) e.out_of_turn = out_of_turn;
	}

	ui.caption(string::tformat("POINTS FOR %s", self.name(other).to_upper_tcopy()), X, 340);
	for (int points = 4; points <= 7; points++)
	{
		Rect r = { X + (float)(points - 4) * 324, 362, 308, 168 };
		bool enabled = points >= s.min_penalty();
		int id = ID_VALUE + points;
		if (ui.clicked(id, r, enabled)) e.points = points;
		bool chosen = e.points == points;
		Rect b = r;
		if (enabled)
		{
			b = ui.face(id, r, chosen ? ACTIVE_TOP : GREY_TOP, chosen ? ACTIVE_BOTTOM : GREY_BOTTOM, 20);
			if (chosen) ui.draw.outline(b, 20, 4, GOLD);
		}
		else
		{
			ui.draw.rounded(r, 20, PANEL_BOTTOM);
			ui.draw.outline(r, 20, 1.5f, PANEL_LINE);
		}
		ui.draw.ball(b.x + 92, b.cy(), 52, ball_color(rules::ball_of(points)), enabled ? 0.0f : 0.82f);
		ui.text(&f.display, string::tformat("%d", points), b.x + 218, b.cy() - 14, 104, enabled ? IVORY : FAINT, CENTRE);
		String what = points == 4 ? "or a lower ball" : (points == 7 ? "or before naming" : "");
		ui.text(&f.text, what, b.x + 218, b.bottom() - 26, 20, MUTED, CENTRE);
	}

	if (e.out_of_turn)
	{
		ui.text(&f.text, string::tformat("%s's turn goes on as before.", self.name(s.striker)), gfx::PAGE_W * 0.5f, 660, 32, MUTED, CENTRE);
		if (ui.button(ID_PENALTY_GO, { X + 320, 730, 640, 130 }, string::tformat("%d points for %s", e.points, self.name(other)), STOP, size: 40))
		{
			self.close_dialog();
			self.play({ .kind = PENALTY, .points = (char)e.points });
		}
		return;
	}
	if (s.only_black())
	{
		ui.text(&f.text, "With only the black left, a foul ends the frame unless the scores are level.", gfx::PAGE_W * 0.5f, 660, 32, MUTED, CENTRE);
		if (ui.button(ID_FRAME_ENDS, { X + 320, 730, 640, 130 }, string::tformat("%d points for %s", e.points, self.name(other)), STOP, size: 40))
		{
			self.finish_foul(OPPONENT);
		}
		return;
	}

	if (s.reds > 0)
	{
		ui.text(&f.label, "Reds pocketed in the foul", X, 590, 32, IVORY);
		ui.text(&f.text, "they stay off the table and score nothing", X, 626, 24, MUTED);
		if (ui.button(ID_REDS_LESS, { X + W - 420, 562, 120, 84 }, "−", enabled: e.reds > 0, size: 48)) e.reds--;
		ui.text(&f.display, string::tformat("%d", e.reds), X + W - 210, 604, 72, e.reds ? GOLD : IVORY, CENTRE);
		if (ui.button(ID_REDS_MORE, { X + W - 120, 562, 120, 84 }, "+", enabled: e.reds < s.reds, size: 48)) e.reds++;
	}

	ui.caption("WHAT HAPPENS NEXT", X, 700);
	String striker = self.name(s.striker);
	String next = self.name(s.opponent());
	const float BW = 632;
	const float BH = 116;
	if (ui.button(ID_AFTER, { X, 722, BW, BH }, string::tformat("%s plays", next), GO, "from where the balls lie", size: 36)) self.finish_foul(OPPONENT);
	if (ui.button(ID_AFTER + 1, { X + 648, 722, BW, BH }, string::tformat("%s has a free ball", next), sub: "snookered by the foul", size: 36)) self.finish_foul(FREE_BALL);
	if (ui.button(ID_AFTER + 2, { X, 852, BW, BH }, string::tformat("%s plays again", striker), sub: "from where the balls lie", size: 36)) self.finish_foul(PLAY_AGAIN);
	bool warned = s.miss_warning();
	float w = warned ? 308 : BW;
	if (ui.button(ID_AFTER + 3, { X + 648, 852, w, BH }, warned ? "Miss, balls back" : "Miss: balls back", sub: string::tformat("%s plays the stroke again", striker), size: warned ? 30.0f : 36.0f)) self.finish_foul(REPLACED);
	if (warned && ui.button(ID_AFTER + 4, { X + 648 + 324, 852, 308, BH }, "Frame lost", STOP, string::tformat("miss no. %d, after a warning", s.misses + 1), size: 30)) self.finish_foul(AWARD);
}

fn void App.finish_foul(&self, AfterFoul after)
{
	self.close_dialog();
	// With the balls put back, so are the reds that went down.
	int reds = after == REPLACED ? 0 : self.foul.reds;
	self.play({ .kind = FOUL, .points = (char)self.foul.points, .reds = (char)reds, .after = after });
}

// ---------------------------------------------------------------------------------------------
// The end of a frame

fn void App.result_dialog(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	if (s.phase == DRAWING_LOTS)
	{
		self.lots_dialog();
		return;
	}
	Fonts* f = &ui.fonts;
	bool match_over = s.phase == MATCH_OVER;
	String winner = self.name(s.winner);
	String title = string::tformat(match_over ? "%s wins the match" : "Frame to %s", winner);
	Rect card = { 360, 130, 1200, 820 };
	self.dialog_card(card, "", closable: false);
	ui.text(&f.display, title, card.cx(), card.y + 92, f.display.fit(title, 96, card.w - 120), GOLD, CENTRE);
	ui.text(&f.text, self.reason_text(), card.cx(), card.y + 166, 30, MUTED, CENTRE);

	for (int i = 0; i < 2; i++)
	{
		float x = card.cx() + (i == 0 ? -330 : 330);
		Color c = i == s.winner ? IVORY : MUTED;
		ui.text(&f.label, self.name(i), x, card.y + 246, f.label.fit(self.name(i), 40, 420), c, CENTRE);
		ui.text(&f.display, string::tformat("%d", s.score[i]), x, card.y + 356, 200, c, CENTRE);
		ui.text(&f.text, string::tformat("Best break %d", s.best_break[i]), x, card.y + 462, 28, MUTED, CENTRE);
	}
	ui.caption("FRAMES", card.cx(), card.y + 290, CENTRE);
	ui.text(&f.display, string::tformat("%d : %d", s.frames[0], s.frames[1]), card.cx(), card.y + 356, 92, IVORY, CENTRE);

	self.frame_list(card.cx(), card.y + 540, card.w - 120);

	float y = card.bottom() - 170;
	float x = card.x + 60;
	float w = card.w - 120;
	if (ui.button(ID_UNDO, { x, y, 230, 116 }, "Undo")) self.undo();
	if (!match_over)
	{
		if (ui.button(ID_NEXT_FRAME, { x + 246, y, w - 246, 116 }, string::tformat("Set up frame %d", s.frame + 1), GO, string::tformat("%s breaks off", self.name(1 - s.breaker)), size: 42))
		{
			self.play({ .kind = NEXT });
		}
		return;
	}
	float half = (w - 246 - 16) * 0.5f;
	if (ui.button(ID_NEW_MATCH, { x + 246, y, half, 116 }, "New match", size: 38)) self.new_match();
	if (ui.button(ID_REMATCH, { x + 262 + half, y, half, 116 }, "Play again", GO, "same players, the other breaks", size: 38))
	{
		self.take_over_settings();
		self.config.first = 1 - self.config.first;
		self.start_match();
	}
}

fn String App.reason_text(&self)
{
	State* s = &self.match.now;
	String loser = self.name(1 - s.winner);
	switch (s.reason)
	{
		case NONE:
		case BLACK: return "Decided on the black";
		case RESPOT: return "Decided on the re-spotted black";
		case CONCEDED: return string::tformat("%s conceded", loser);
		case CLAIMED: return "Claimed: more than seven ahead with only the black left";
		case UNREACHABLE: return string::tformat("%s is more than seven behind with only the black left", loser);
		case MISSES: return string::tformat("Awarded after %s missed again", loser);
	}
}

<* The scores of the latest frames, as many as fit, side by side. *>
fn void App.frame_list(&self, float cx, float y, float width)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	const float W = 128;
	const float GAP = 10;
	int count = min(s.history_count, (int)((width + GAP) / (W + GAP)));
	float x = cx - ((float)count * (W + GAP) - GAP) * 0.5f;
	for (int i = s.history_count - count; i < s.history_count; i++, x += W + GAP)
	{
		FrameResult* r = &s.history[i];
		ui.draw.rounded({ x, y - 32, W, 78 }, 12, PANEL_BOTTOM);
		ui.draw.outline({ x, y - 32, W, 78 }, 12, 1.5f, PANEL_LINE);
		ui.text(&ui.fonts.text, string::tformat("Frame %d", i + 1), x + W * 0.5f, y - 12, 20, MUTED, CENTRE);
		ui.text(&ui.fonts.display, string::tformat("%d", r.score[0]), x + W * 0.5f - 12, y + 22, 34, r.winner == 0 ? GOLD : MUTED, RIGHT);
		ui.text(&ui.fonts.display, ":", x + W * 0.5f, y + 20, 34, FAINT, CENTRE);
		ui.text(&ui.fonts.display, string::tformat("%d", r.score[1]), x + W * 0.5f + 12, y + 22, 34, r.winner == 1 ? GOLD : MUTED, LEFT);
	}
}

<* Level scores after the black: it is spotted again and lots decide who plays first (3.4(b)). *>
fn void App.lots_dialog(&self)
{
	Ui* ui = &self.ui;
	Fonts* f = &ui.fonts;
	State* s = &self.match.now;
	Rect card = { 410, 220, 1100, 640 };
	self.dialog_card(card, "", closable: false);
	ui.text(&f.display, string::tformat("%d all: re-spotted black", s.score[0]), card.cx(), card.y + 86, 80, GOLD, CENTRE);
	String note = self.lots < 0 ? "Draw lots. The winner chooses who plays first, from the D."
		: string::tformat("%s won the draw and chooses who plays first.", self.name(self.lots));
	ui.text(&f.text, note, card.cx(), card.y + 162, 30, self.lots < 0 ? MUTED : IVORY, CENTRE);
	for (int i = 0; i < 2; i++)
	{
		if (ui.button(ID_PLAYER + i, { card.x + 60 + (float)i * 498, card.y + 230, 482, 170 }, self.name(i), GO, "plays first", size: 46))
		{
			self.play({ .kind = DRAW, .player = (char)i });
			return;
		}
	}
	if (ui.button(ID_LOTS, { card.x + 60, card.y + 450, 482, 110 }, "Draw lots")) self.lots = draw_lots();
	if (ui.button(ID_UNDO, { card.x + 558, card.y + 450, 482, 110 }, "Undo")) self.undo();
}
