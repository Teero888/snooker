<* What else the desk below the board can show: the menu, a foul, a concession, and the end of a frame. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match, std::math @norecurse;

<* The title of a form with its way out. *>
fn void App.form(&self, String title, Text close = CANCEL)
{
	self.ui.bold(title, LEFT_X, 664, 48, TEXT, width: 1560);
	if (self.ui.button(ID_FORM_CLOSE, { 1672, 632, 200, 64 }, tr(close), 32)) self.close_dialog();
}

fn void App.heading(&self, String s, float x, float y, float width) => self.ui.medium(s, x, y, 34, TEXT_2, width: width);

fn void App.language_buttons(&self, float x, float y, float w, float h, float step, float size)
{
	// German first, as it is in the alphabet.
	Language[2] order = { GERMAN, ENGLISH };
	foreach (i, l : order)
	{
		if (self.ui.option(ID_LANGUAGE + l.ordinal, { x + (float)i * step, y, w, h }, l.name, size, language == l)) self.set_language(l);
	}
}

fn void App.menu_desk(&self)
{
	const float W = 592;
	const float H = 148;
	const float[3] X = { 48, 664, 1280 };
	const float[2] Y = { 728, 892 };
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	self.form(tr(MENU), CLOSE);
	bool playing = self.screen == GAME && s.phase == PLAYING;
	if (ui.button(ID_MENU_CONCEDE, { X[0], Y[0], W, H }, tr(CONCEDE_FRAME), 40, enabled: playing)) self.open_dialog(CONCEDE);
	if (ui.button(ID_MENU_RERACK, { X[1], Y[0], W, H }, tr(playing && s.respotted ? Text.SPOT_BLACK : Text.RESTART_FRAME), 40, PLAIN, tr(STALEMATE), enabled: playing))
	{
		self.close_dialog();
		self.play({ .kind = RERACK });
	}
	if (ui.button(ID_MENU_NEW, { X[2], Y[0], W, H }, tr(NEW_MATCH), 40, enabled: self.screen == GAME))
	{
		self.close_dialog();
		self.new_match();
	}
	if (ui.button(ID_MENU_FULLSCREEN, { X[0], Y[1], W, H }, tr(self.window.fullscreen ? Text.LEAVE_FULL : Text.FULL_SCREEN), 40))
	{
		self.close_dialog();
		self.window.set_fullscreen(!self.window.fullscreen);
	}
	self.language_buttons(X[1], Y[1], 288, H, 304, 40);
	if (ui.button(ID_MENU_QUIT, { X[2], Y[1], W, H }, tr(CLOSE_PROGRAM), 40, PLAIN, self.match.running ? tr(MATCH_IS_KEPT) : "")) self.window.closing = true;
}

fn void App.concede_desk(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	self.form(say(WHO_CONCEDES, s.frame));
	// Each button is below the field of its player.
	for (int i = 0; i < 2; i++)
	{
		String sub = say(WINS_THE_FRAME, self.name(1 - i));
		if (ui.button(ID_PLAYER + i, { LEFT_X + (float)i * HALF, 728, 864, 176 }, self.name(i), 56, PLAIN, sub, 34))
		{
			self.close_dialog();
			self.play({ .kind = CONCEDE, .player = (char)i });
		}
	}
	// Section 4, Rule 2(b)
	bool allowed = s.points_short(0) > 0 || s.points_short(1) > 0;
	if (!allowed) ui.medium(tr(CONCEDE_RULE), LEFT_X, 984, 34, WARNING, width: RIGHT_END - LEFT_X);
}

// ---------------------------------------------------------------------------------------------
// Fouls

fn void App.open_foul(&self)
{
	self.foul = { .points = self.match.now.min_penalty() };
	self.open_dialog(FOUL);
}

fn void App.foul_desk(&self)
{
	const float MIDDLE_X = 432;
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	FoulEntry* e = &self.foul;
	int offender = e.out_of_turn ? s.opponent() : s.striker;
	String other = self.name(1 - offender);
	self.form(tr(FOUL));

	self.heading(tr(BY), LEFT_X, 728, 352);
	if (ui.option(ID_OFFENDER, { LEFT_X, 760, 352, 132 }, self.name(s.striker), 36, !e.out_of_turn)) e.out_of_turn = false;
	if (ui.option(ID_OFFENDER + 1, { LEFT_X, 908, 352, 132 }, self.name(s.opponent()), 36, e.out_of_turn)) e.out_of_turn = true;

	self.heading(say(POINTS_FOR, other), MIDDLE_X, 728, LEFT_END - MIDDLE_X);
	self.foul_points(MIDDLE_X, 760);

	self.heading(tr(THEN), RIGHT_X, 728, RIGHT_W);
	if (e.out_of_turn || s.only_black())
	{
		if (ui.button(ID_FOUL_GO, { RIGHT_X, 760, RIGHT_W, 132 }, say(N_POINTS_TO, e.points, other), 44, PRIMARY))
		{
			if (!e.out_of_turn)
			{
				self.finish_foul(OPPONENT);
				return;
			}
			self.close_dialog();
			self.play({ .kind = PENALTY, .points = (char)e.points });
			return;
		}
		// On a re-spotted black any infringement ends the frame, also one out of turn (3.4(b)(iv)).
		if (e.out_of_turn && !s.respotted)
		{
			self.heading(say(STAYS, self.name(s.striker)), RIGHT_X, 948, RIGHT_W);
		}
		else
		{
			self.heading(tr(ENDS_FRAME), RIGHT_X, 948, RIGHT_W);
			self.heading(tr(ENDS_FRAME_2), RIGHT_X, 996, RIGHT_W);
		}
		return;
	}

	if (s.reds > 0)
	{
		ui.bold(tr(REDS_POCKETED), MIDDLE_X, 984, 36, TEXT, width: 400);
		if (ui.button(ID_REDS_LESS, { 852, 928, 104, 112 }, "−", 52, enabled: e.reds > 0)) e.reds--;
		ui.bold(string::tformat("%d", e.reds), 996, 984, 64, TEXT, CENTRE);
		if (ui.button(ID_REDS_MORE, { 1036, 928, 104, 112 }, "+", 52, enabled: e.reds < s.reds)) e.reds++;
	}

	// After two misses in a row the next one can cost the frame, which takes a fifth button.
	String striker = self.name(s.striker);
	bool warned = s.miss_warning();
	float h = warned ? 84 : 132;
	float y2 = warned ? 858 : 908;
	float size = warned ? 32 : 38;
	float sub_size = warned ? 26 : 28;
	if (ui.button(ID_AFTER, { RIGHT_X, 760, HALF_W, h }, other, size, PRIMARY, tr(PLAYS_NEXT), sub_size)) self.finish_foul(OPPONENT);
	if (ui.button(ID_AFTER + 1, { HALF_X, 760, HALF_W, h }, tr(FREE_BALL), size, PLAIN, say(FOR_PLAYER, other), sub_size)) self.finish_foul(FREE_BALL);
	if (ui.button(ID_AFTER + 2, { RIGHT_X, y2, HALF_W, h }, striker, size, PLAIN, tr(PLAYS_AGAIN), sub_size)) self.finish_foul(PLAY_AGAIN);
	if (ui.button(ID_AFTER + 3, { HALF_X, y2, HALF_W, h }, tr(FOUL_AND_MISS), size, PLAIN, tr(BALLS_PUT_BACK), sub_size)) self.finish_foul(REPLACED);
	if (warned && ui.button(ID_AFTER + 4, { RIGHT_X, 956, RIGHT_W, 84 }, say(FRAME_AWARDED, s.misses + 1, other), 34, STOP)) self.finish_foul(AWARD);
}

<* The four penalties as balls; what is less than the ball on is not a choice. *>
fn void App.foul_points(&self, float x, float y)
{
	const float W = 177;
	const float H = 152;
	Ui* ui = &self.ui;
	int least = self.match.now.min_penalty();
	ui.draw.rounded({ x, y, 4 * W, H }, RADIUS, FIELD);
	Rect block = { x + (float)(least - 4) * W, y, (float)(8 - least) * W, H };
	for (int points = 4; points <= 7; points++)
	{
		Rect r = { x + (float)(points - 4) * W, y, W, H };
		int id = ID_VALUE + points;
		bool enabled = points >= least;
		if (ui.clicked(id, r, enabled)) self.foul.points = points;
		bool chosen = self.foul.points == points;
		if (enabled)
		{
			Color c = chosen ? ui.fill(id, Kind.CHOSEN.normal, Kind.CHOSEN.hover, Kind.CHOSEN.pressed) : ui.fill(id, CELL, CELL_HOVER, CELL_PRESSED);
			ui.draw.rounded_part(block, r, RADIUS, c);
		}
		if (chosen) ui.draw.ring(r.cx(), r.cy(), 64, 5, BALL_COLORS[0].base);
		ui.numbered_ball(r.cx(), r.cy(), enabled ? 52.0f : 44.0f, rules::ball_of(points), points, enabled ? 56.0f : 44.0f, enabled, FIELD);
	}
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

fn void App.result_desk(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	bool match_over = s.phase == MATCH_OVER;
	ui.bold(say(match_over ? Text.WINS_MATCH : Text.FRAME_TO, self.name(s.winner)), LEFT_X, 684, 72, TEXT, width: LEFT_END - LEFT_X);
	ui.medium(self.reason_text(), LEFT_X, 756, 36, TEXT_2, width: LEFT_END - LEFT_X);
	self.score_sheet();

	self.undo_button();
	Rect go = { RIGHT_X, 768, RIGHT_W, 136 };
	if (!match_over)
	{
		if (ui.button(ID_NEXT_FRAME, go, say(SET_UP_FRAME, s.frame + 1), 48, PRIMARY, say(X_BREAKS_OFF, self.name(1 - s.breaker)), 32)) self.play({ .kind = NEXT });
		return;
	}
	if (ui.button(ID_NEW_MATCH, { RIGHT_X, 920, HALF_W, 120 }, tr(NEW_MATCH), 40))
	{
		self.new_match();
		return;
	}
	if (ui.button(ID_REMATCH, go, tr(PLAY_AGAIN), 48, PRIMARY, say(X_BREAKS_OFF, self.name(1 - s.config.first)), 32))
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
		case BLACK: return tr(BY_BLACK);
		case RESPOT: return tr(BY_RESPOT);
		case CONCEDED: return say(BY_CONCEDING, loser);
		case CLAIMED: return tr(BY_CLAIM);
		case UNREACHABLE: return say(BY_DISTANCE, loser);
		case MISSES: return say(BY_MISSES, loser);
	}
}

<* The scores of the latest frames, a column each. *>
fn void App.score_sheet(&self)
{
	const int COLUMNS = 6;
	const float X = 468; // right edge of the first column
	const float STEP = 84;
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	int count = min(s.history_count, COLUMNS);
	ui.medium(tr(FRAME), LEFT_X, 832, 30, TEXT_2);
	ui.medium(tr(BEST_BREAK), LEFT_END, 832, 30, TEXT_2, RIGHT);
	ui.draw.rect({ LEFT_X, 860, LEFT_END - LEFT_X, 2 }, LINE);
	ui.draw.rect({ LEFT_X, 942, LEFT_END - LEFT_X, 1 }, LINE_WEAK);
	for (int p = 0; p < 2; p++)
	{
		float y = p == 0 ? 904 : 980;
		ui.bold(self.name(p), LEFT_X, y, 38, TEXT, width: 320);
		ui.bold(string::tformat("%d", s.best_break[p]), LEFT_END, y, 38, TEXT, RIGHT);
	}
	for (int i = 0; i < count; i++)
	{
		FrameResult* r = &s.history[s.history_count - count + i];
		float x = X + (float)i * STEP;
		ui.medium(string::tformat("%d", s.frame - count + 1 + i), x, 832, 30, TEXT_2, RIGHT);
		for (int p = 0; p < 2; p++)
		{
			String score = string::tformat("%d", r.score[p]);
			float y = p == 0 ? 904 : 980;
			if (r.winner == p) { ui.bold(score, x, y, 38, TEXT, RIGHT); } else { ui.medium(score, x, y, 38, TEXT_LOST, RIGHT); }
		}
	}
}

<* Level scores after the black: it is spotted again and lots decide who plays first (3.4(b)). *>
fn void App.lots_desk(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	ui.bold(say(RESPOTTED, s.score[0]), LEFT_X, 664, 48, TEXT);
	self.heading(self.lots < 0 ? tr(DRAW_FOR_START) : say(CHOOSES_START, self.name(self.lots)), LEFT_X, 724, RIGHT_END - LEFT_X);
	self.undo_button();
	// The next step until it is done; then the choice is the winner's.
	if (ui.button(ID_LOTS, { LEFT_X, 920, 864, 120 }, tr(DRAW_LOTS), 44, self.lots < 0 ? Kind.PRIMARY : Kind.PLAIN)) self.lots = draw_lots();
	for (int i = 0; i < 2; i++)
	{
		if (ui.button(ID_PLAYER + i, { LEFT_X + (float)i * HALF, 768, 864, 136 }, self.name(i), 52, PLAIN, tr(PLAYS_FIRST), 32))
		{
			self.play({ .kind = DRAW, .player = (char)i });
			return;
		}
	}
}
