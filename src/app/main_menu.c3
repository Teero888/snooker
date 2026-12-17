<* The first screen: everything that is not part of a match. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match, snooker::store;

fn void App.main_menu(&self)
{
	const float Y = 664;
	const float H = 184;
	const float Y2 = 880;
	const float H2 = 160;
	Ui* ui = &self.ui;
	ui.main_picture();
	if (self.save_failed) ui.medium(tr(CANNOT_SAVE), LEFT_X, 560, 34, WARNING_CLOTH);

	Match* m = &self.match;
	bool over = m.now.phase == MATCH_OVER;
	if (m.running && m.can_undo())
	{
		String sub = say(MATCH_LINE, self.name(0), self.name(1), m.now.frame);
		if (over) sub = string::tformat("%s  %d – %d  %s", self.name(0), m.now.frames[0], m.now.frames[1], self.name(1));
		if (ui.button(Id.CONTINUE, { LEFT_X, Y, LEFT_END - LEFT_X, H }, tr(over ? Text.LAST_RESULT : Text.CONTINUE_MATCH), 60,
			over ? Kind.PLAIN : Kind.PRIMARY, sub, 36, key: over ? 'C' : gfx::KEY_ENTER))
		{
			self.snap();
			self.show(GAME);
			return;
		}
		if (ui.button(Id.NEW_MATCH, { RIGHT_X, Y, RIGHT_W, H }, tr(NEW_MATCH), 60, over ? Kind.PRIMARY : Kind.PLAIN, key: over ? gfx::KEY_ENTER : 'N'))
		{
			self.new_match();
			return;
		}
	}
	else if (ui.button(Id.NEW_MATCH, { LEFT_X, Y, RIGHT_END - LEFT_X, H }, tr(NEW_MATCH), 60, PRIMARY, key: gfx::KEY_ENTER))
	{
		self.new_match();
		return;
	}

	if (ui.button(Id.PLAYERS, { LEFT_X, Y2, 530, H2 }, tr(PLAYERS), 44, PLAIN, tr(STATISTICS), 30, key: 'P'))
	{
		self.open_players();
		return;
	}
	// German first, as it is in the alphabet.
	Language[2] order = { GERMAN, ENGLISH };
	foreach (i, l : order)
	{
		if (ui.option(Id.LANGUAGE + l.ordinal, { 610 + (float)i * 273, Y2, 257, H2 }, l.name, 36, language == l, 'L')) self.set_language(l);
	}
	if (ui.button(Id.FULLSCREEN, { RIGHT_X, Y2, HALF_W, H2 }, tr(self.window.fullscreen ? Text.LEAVE_FULL : Text.FULL_SCREEN), 36, key: gfx::KEY_F11))
	{
		self.window.set_fullscreen(!self.window.fullscreen);
	}
	if (ui.button(Id.QUIT, { HALF_X, Y2, HALF_W, H2 }, tr(CLOSE_PROGRAM), 36, key: 'Q')) self.window.closing = true;
}

<* The top end of the table with the name of the game. *>
fn void Ui.main_picture(&self)
{
	const float R = 46;
	const float CY = 330;
	const float CUSHION = 36;
	const float PINK_X = 1060;
	self.draw.band(0, DESK_Y, CLOTH);
	self.draw.band(0, CUSHION, CLOTH_DARK);
	self.draw.band(CUSHION, 3, CUSHION_EDGE);
	self.draw.band(CUSHION + 3, 7, CLOTH_SHADE);
	self.draw.band(DESK_Y, 4, CLOTH_DARK);

	self.bold("Snooker", LEFT_X - 8, CY, 208, TEXT);
	self.ball(PINK_X, CY, R, PINK);
	float apex = PINK_X + 2 * R + 2;
	for (int row = 0; row < 5; row++)
	{
		for (int i = 0; i <= row; i++)
		{
			self.ball(apex + (float)row * R * 1.7320508f, CY + ((float)i - (float)row * 0.5f) * 2 * R, R, RED);
		}
	}
	self.ball(1740, CY, R, BLACK);
}
