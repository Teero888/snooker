<* The upper part of the screen: the strip along the top, and the board with one field per player. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match;

const float HALF = gfx::PAGE_W / 2;
const float SCORE_PER_SECOND = 20;

<* The strip of a match: which frame this is, and the buttons for everything that is not part of playing. *>
fn void App.strip(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	ui.draw.band(0, STRIP_H, PAGE);
	String of;
	switch (s.config.best_of)
	{
		case 0: of = tr(STRIP_OPEN);
		case 1: of = tr(STRIP_ONE);
		default: of = say(STRIP_BEST_OF, s.config.best_of);
	}
	float w = ui.bold(say(FRAME_NO, s.frame), LEFT_X, 48, 44, TEXT);
	ui.medium(of, LEFT_X + w + 20, label_y(48, 44, 36), 36, TEXT_2);
	self.save_warning();
	bool free = self.dialog == NONE;
	// Far from Undo: that one stays where it is, and a second click on it never plays something again.
	if (free && self.match.can_redo() && ui.button(Id.REDO, { 1384, 16, 240, 64 }, tr(REDO), 32, key: 'Y')) self.redo();
	if (ui.button(Id.MENU, STRIP_BUTTON, tr(GAME_MENU), 32, enabled: free, key: gfx::KEY_ESCAPE)) self.open_dialog(MENU);
}

<* The player whose field is green: at the table, or the winner (-1: nobody). *>
fn int App.lit_player(&self)
{
	State* s = &self.match.now;
	switch (s.phase)
	{
		case RACKED:
		case PLAYING: return s.striker;
		case DRAWING_LOTS: return -1;
		case FRAME_OVER:
		case MATCH_OVER: return s.winner;
	}
}

<* The ground of a player's field, out to the edge of the window. *>
fn void App.field(&self, int player, Color c) => self.ui.draw.span((float)player * HALF, (float)(player + 1) * HALF, STRIP_H, DESK_Y - STRIP_H, c);

<* A mark for every frame that is needed to win the match, light for those that are won. *>
fn void App.frame_marks(&self, int side, float x, Color won, Color open)
{
	State* s = &self.match.now;
	if (s.config.best_of <= 1) return;
	for (int i = 0; i < s.config.best_of / 2 + 1; i++)
	{
		self.ui.draw.rect({ x + (float)i * 44, 216, 36, 8 }, i < s.frames[side] ? won : open);
	}
}

fn void App.board(&self)
{
	Ui* ui = &self.ui;
	State* s = &self.match.now;
	bool playing = s.phase == PLAYING || s.phase == RACKED;
	bool match_over = s.phase == MATCH_OVER;
	for (int i = 0; i < 2; i++) self.field(i, FIELD.mix(CLOTH, self.lit[i]));
	// Two grey fields would run into one.
	if (self.lit_player() < 0) ui.draw.rect({ HALF - 2, STRIP_H, 4, DESK_Y - STRIP_H }, PAGE);
	for (int i = 0; i < 2; i++)
	{
		float lit = self.lit[i];
		float left = (float)i * HALF + LEFT_X;
		float right = (float)(i + 1) * HALF - LEFT_X;
		Color second = TEXT_2.mix(TEXT_2_CLOTH, lit);

		float w = ui.bold(self.name(i), left, 166, 64, TEXT, width: 536);
		if (playing && s.striker == i) ui.draw.circle(left + w + 38, 166, 18, BALL_COLORS[0].base);

		self.frame_marks(i, left, TEXT, LINE.mix(CLOTH_DARK, lit));

		// Once the match is decided, the board shows its result.
		int number = s.frames[i];
		if (!match_over)
		{
			w = ui.bold(string::tformat("%d", s.frames[i]), right, 166, 88, TEXT, RIGHT);
			ui.medium(tr(FRAMES_WON), right - w - 16, label_y(166, 88, 36), 36, second, RIGHT);
			number = (int)(self.shown_score[i] + 0.5f);
		}
		else
		{
			ui.medium(tr(FRAMES_WON), right, 166, 36, second, RIGHT);
		}
		// At this size the space beside the last digit shows, most of all beside a 1.
		String big = string::tformat("%d", number);
		ui.bold(big, right - 8 + ui.fonts.bold.right_bearing(big, 400), 384, 400, SCORE_WAITING.mix(TEXT, lit), RIGHT);

		if (s.phase != PLAYING && s.phase != DRAWING_LOTS) continue;
		if (s.best_break[i] > 0) ui.medium(say(BEST_BREAK_N, s.best_break[i]), right, 576, 40, second, RIGHT);
		int snookers = s.snookers_needed(i);
		int lead = s.score[i] - s.score[1 - i];
		if (snookers > 0)
		{
			ui.medium(say(snookers == 1 ? Text.NEEDS_SNOOKER : Text.NEEDS_SNOOKERS, snookers), left, 576, 40, WARNING.mix(WARNING_CLOTH, lit));
		}
		else if (lead > 0)
		{
			ui.medium(say(N_AHEAD, lead), left, 576, 40, second);
		}
	}
}
