<* What else the desk below the board can show: the game menu, a foul, a concession, and the end of a frame. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match, std::math @norecurse;

faultdef NOTHING_CHOSEN;

<* The title of a form with its way out. *>
fn void App.form(&self, String title, Text close = CANCEL, float close_w = 232)
{
	self.ui.bold(title, LEFT_X, 664, 48, TEXT, width: RIGHT_END - LEFT_X - close_w - 32);
	if (self.ui.button(Id.FORM_CLOSE, { RIGHT_END - close_w, 632, close_w, 64 }, tr(close), 32, key: gfx::KEY_ESCAPE)) self.close_dialog();
}

fn void App.heading(&self, String s, float x, float y, float width) => self.ui.medium(s, x, y, 34, TEXT_2, width: width);

fn void App.menu_desk(&self)
{
	const float W = 592;
	const float H = 176;
	const float Y = 744;
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	self.form(tr(GAME_MENU), BACK_TO_GAME, 342);
	bool playing = s.phase == PLAYING;
	// Section 4, Rule 2(b)
	bool may_concede = playing && s.can_concede();
	if (ui.button(Id.CONCEDE, { 48, Y, W, H }, tr(CONCEDE_FRAME), 42, PLAIN, playing && !may_concede ? tr(CONCEDE_RULE) : "", 28, may_concede, 'C'))
	{
		self.open_dialog(CONCEDE);
		return;
	}
	String restart = tr(playing && s.respotted ? Text.SPOT_BLACK : Text.RESTART_FRAME);
	if (ui.button(Id.RERACK, { 664, Y, W, H }, restart, 42, PLAIN, playing ? tr(STALEMATE) : "", 28, playing, 'R'))
	{
		self.close_dialog();
		self.play({ .kind = RERACK });
		return;
	}
	if (ui.button(Id.MAIN_MENU, { 1280, Y, W, H }, tr(MAIN_MENU), 42, PLAIN, tr(MATCH_IS_KEPT), 28, key: 'M')) self.show(MAIN);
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
		if (ui.button(Id.PLAYER + i, { LEFT_X + (float)i * HALF, 744, 864, 176 }, self.name(i), 56, PLAIN, sub, 34, key: (char)('1' + i)))
		{
			self.close_dialog();
			self.play({ .kind = CONCEDE, .player = (char)i });
			return;
		}
	}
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
	String hint = tr(FOUL_VALUE);
	if (s.on == COLOUR && !e.out_of_turn) hint = hint.tconcat(" ").tconcat(tr(NO_COLOUR_NAMED));
	ui.medium(hint, MIDDLE_X, 666, 30, TEXT_2, width: 1180);

	self.heading(tr(BY), LEFT_X, 728, 352);
	if (ui.option(Id.OFFENDER, { LEFT_X, 760, 352, 132 }, self.name(s.striker), 36, !e.out_of_turn, gfx::KEY_TAB)) e.out_of_turn = false;
	if (ui.option(Id.OFFENDER + 1, { LEFT_X, 908, 352, 132 }, self.name(s.opponent()), 36, e.out_of_turn, gfx::KEY_TAB)) e.out_of_turn = true;

	self.heading(say(POINTS_FOR, other), MIDDLE_X, 728, LEFT_END - MIDDLE_X);
	self.foul_points(MIDDLE_X, 760);

	self.heading(tr(THEN), RIGHT_X, 728, RIGHT_W);
	if (e.out_of_turn || s.only_black())
	{
		if (ui.button(Id.FOUL_GO, { RIGHT_X, 760, RIGHT_W, 132 }, say(N_POINTS_TO, e.points, other), 44, PRIMARY, key: gfx::KEY_ENTER))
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
		if (ui.button(Id.REDS_LESS, { 852, 928, 104, 112 }, "−", 52, enabled: e.reds > 0, key: '-')) e.reds--;
		ui.bold(string::tformat("%d", e.reds), 996, 984, 64, TEXT, CENTRE);
		if (ui.button(Id.REDS_MORE, { 1036, 928, 104, 112 }, "+", 52, enabled: e.reds < s.reds, key: '+')) e.reds++;
	}
	self.after_foul(other);
}

<* How it goes on, as far as the rules allow it: from where the balls lie, or with the balls put back. *>
fn void App.after_foul(&self, String other)
{
	const float H = 88;
	const float SIZE = 32;
	const float SUB = 26;
	const float[3] Y = { 760, 856, 952 };
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	int points = self.foul.points;
	AfterFoul? chosen = NOTHING_CHOSEN~;
	if (ui.button(Id.AFTER + AfterFoul.OPPONENT.ordinal, { RIGHT_X, Y[0], HALF_W, H }, other, SIZE, PRIMARY, tr(PLAYS_NEXT), SUB, key: gfx::KEY_ENTER)) chosen = OPPONENT;
	if (ui.button(Id.AFTER + AfterFoul.FREE_BALL.ordinal, { HALF_X, Y[0], HALF_W, H }, tr(FREE_BALL), SIZE, PLAIN, say(FOR_PLAYER, other), SUB, key: 'F')) chosen = FREE_BALL;
	if (ui.button(Id.AFTER + AfterFoul.PLAY_AGAIN.ordinal, { RIGHT_X, Y[1], HALF_W, H }, self.name(s.striker), SIZE, PLAIN, tr(PLAYS_AGAIN), SUB, key: 'A')) chosen = PLAY_AGAIN;
	Rect miss = { HALF_X, Y[1], HALF_W, H };
	if (s.can_replace_miss())
	{
		// 3.14(a)(i): when penalty points are needed, only an intentional miss is one.
		Text sub = s.only_intentional_miss(points) ? Text.ONLY_INTENTIONAL : Text.BALLS_PUT_BACK;
		if (ui.button(Id.AFTER + AfterFoul.REPLACED.ordinal, miss, tr(FOUL_AND_MISS), SIZE, PLAIN, tr(sub), SUB, key: 'M')) chosen = REPLACED;
	}
	else if (ui.button(Id.AFTER + AfterFoul.ANYWHERE.ordinal, miss, tr(FOUL_AND_MISS), SIZE, PLAIN, tr(WHITE_ANYWHERE), SUB, !s.penalty_points_needed(points), 'M'))
	{
		chosen = ANYWHERE;
	}
	if (ui.button(Id.AFTER + AfterFoul.RESTORED.ordinal, { RIGHT_X, Y[2], HALF_W, H }, tr(PUT_BALLS_BACK), SIZE, PLAIN, tr(TOUCHED_BEFORE), SUB, key: 'B')) chosen = RESTORED;
	if (s.miss_warning())
	{
		// After two misses in a row the next one can cost the frame.
		if (ui.button(Id.AFTER + AfterFoul.AWARD.ordinal, { HALF_X, Y[2], HALF_W, H }, say(MISS_NUMBER, s.misses + 1), SIZE, STOP, say(FRAME_TO_PLAYER, other), SUB, key: 'L')) chosen = AWARD;
	}
	if (try after = chosen) self.finish_foul(after);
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
		int id = Id.VALUE + points;
		bool enabled = points >= least;
		if (ui.clicked(id, r, enabled, (char)('0' + points))) self.foul.points = points;
		bool chosen = self.foul.points == points;
		if (enabled)
		{
			Kind kind = chosen ? Kind.CHOSEN : Kind.PLAIN;
			ui.ground(id, block, r, kind.normal, kind.hover, kind.pressed);
		}
		if (chosen) ui.draw.ring(r.cx(), r.cy(), 64, 5, BALL_COLORS[0].base);
		ui.numbered_ball(r.cx(), r.cy(), enabled ? 52.0f : 44.0f, rules::ball_of(points), points, enabled ? 56.0f : 44.0f, enabled, FIELD);
	}
}

fn void App.finish_foul(&self, AfterFoul after)
{
	self.close_dialog();
	// With the balls put back, so are the reds that went down.
	int reds = after == REPLACED || after == RESTORED ? 0 : self.foul.reds;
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
	long seconds = match_over ? self.match.seconds() : self.match.frame_seconds();
	float w = seconds > 0 ? ui.medium(say(DURATION, time_text(seconds)), LEFT_END, 756, 36, TEXT_2, RIGHT) + 32 : 0;
	ui.medium(self.reason_text(), LEFT_X, 756, 36, TEXT_2, width: LEFT_END - LEFT_X - w);
	self.score_sheet();

	self.undo_button();
	Rect go = { RIGHT_X, 768, RIGHT_W, 136 };
	if (!match_over)
	{
		if (ui.button(Id.NEXT_FRAME, go, say(SET_UP_FRAME, s.frame + 1), 48, PRIMARY, say(X_BREAKS_OFF, self.name(1 - s.breaker)), 32, key: gfx::KEY_ENTER)) self.play({ .kind = NEXT });
		return;
	}
	if (ui.button(Id.NEW_MATCH, { RIGHT_X, 920, HALF_W, 120 }, tr(NEW_MATCH), 40, key: 'N'))
	{
		self.new_match();
		return;
	}
	if (ui.button(Id.REMATCH, go, tr(PLAY_AGAIN), 48, PRIMARY, say(X_BREAKS_OFF, self.name(1 - s.config.first)), 32, key: gfx::KEY_ENTER))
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
	bool drawn = self.lots >= 0;
	if (ui.button(Id.LOTS, { LEFT_X, 920, 864, 120 }, tr(DRAW_LOTS), 44, drawn ? Kind.PLAIN : Kind.PRIMARY, key: drawn ? 'D' : gfx::KEY_ENTER)) self.lots = draw_lots();
	// The choice is for who has won the draw.
	for (int i = 0; i < 2; i++)
	{
		if (ui.button(Id.PLAYER + i, { LEFT_X + (float)i * HALF, 768, 864, 136 }, self.name(i), 52, PLAIN, tr(PLAYS_FIRST), 32, drawn, (char)('1' + i)))
		{
			self.play({ .kind = DRAW, .player = (char)i });
			return;
		}
	}
}
