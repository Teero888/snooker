<* The screen before a match: who plays, who breaks off, how many reds and frames. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match;

const int[3] RED_CHOICES = { 15, 10, 6 };
const int MAX_BEST_OF = 35;

fn void App.setup_page(&self)
{
	self.page_strip(tr(NEW_MATCH));
	self.setup_board();
	self.setup_desk();
}

fn String App.setup_name(&self, int side) => self.name_of(self.players[side], side);

<* The board before the match: who plays, and who breaks off. *>
fn void App.setup_board(&self)
{
	Ui* ui = &self.ui;
	for (int i = 0; i < 2; i++)
	{
		bool first = self.config.first == i;
		float x = (float)i * HALF + LEFT_X;
		self.field(i, first ? CLOTH : FIELD);
		ui.bold(self.setup_name(i), x, 268, 112, TEXT, width: 864);
		if (first)
		{
			ui.draw.circle(x + 18, 372, 18, BALL_COLORS[0].base);
			ui.medium(tr(BREAKS_OFF), x + 56, 372, 44, TEXT_2_CLOTH);
		}
		if (ui.button(Id.CHOOSE + i, { x, 472, 352, 96 }, tr(CHOOSE_PLAYER), 36, first ? Kind.ON_CLOTH : Kind.PLAIN, key: (char)('1' + i)))
		{
			self.side = i;
			self.page = 0;
			self.open_dialog(CHOOSE);
		}
	}
}

fn void App.setup_desk(&self)
{
	Ui* ui = &self.ui;
	self.heading(tr(THE_BREAK_OFF), LEFT_X, 656, 500);
	for (int i = 0; i < 2; i++)
	{
		if (ui.option(Id.BREAKER + i, { LEFT_X + (float)i * 370, 688, 352, 120 }, self.setup_name(i), 36, self.config.first == i, i == 0 ? gfx::KEY_LEFT : gfx::KEY_RIGHT))
		{
			self.config.first = i;
			self.lots = -1;
		}
	}
	if (ui.button(Id.LOTS, { 788, 688, 352, 120 }, tr(DRAW_LOTS), 36, key: 'D'))
	{
		self.lots = draw_lots();
		self.config.first = self.lots;
	}
	if (self.lots >= 0) ui.medium(say(WON_THE_DRAW, self.setup_name(self.lots)), LEFT_END, 656, 34, TEXT, RIGHT);

	self.heading(tr(REDS), LEFT_X, 888, 500);
	int chosen;
	foreach (i, reds : RED_CHOICES) if (reds == self.config.reds) chosen = (int)i;
	foreach (i, reds : RED_CHOICES)
	{
		Rect r = { LEFT_X + (float)i * 176, 920, 168, 120 };
		int id = Id.REDS + (int)i;
		// The key goes from one to the next.
		bool next = (int)i == (chosen + 1) % 3;
		if (ui.clicked(id, r, true, next ? 'R' : (char)0)) self.config.reds = reds;
		if (i != chosen && r.contains(ui.input.x, ui.input.y)) ui.tip(r, 'R');
		ui.button_ground(id, r, i == chosen ? Kind.CHOSEN : Kind.PLAIN);
		ui.small_triangle(r.x + 50, r.cy(), reds);
		ui.bold(string::tformat("%d", reds), r.x + 132, r.cy(), 44, TEXT, CENTRE);
	}

	const float X = 620;
	self.heading(tr(FRAMES), X, 888, 500);
	int* best_of = &self.config.best_of;
	if (ui.button(Id.FRAMES_LESS, { X, 920, 120, 120 }, "−", 52, enabled: *best_of > 0, key: '-')) *best_of = *best_of <= 1 ? 0 : *best_of - 2;
	if (ui.button(Id.FRAMES_MORE, { X + 400, 920, 120, 120 }, "+", 52, enabled: *best_of < MAX_BEST_OF, key: '+')) *best_of = *best_of == 0 ? 1 : *best_of + 2;
	String frames;
	String note;
	switch (*best_of)
	{
		case 0: frames = tr(OPEN_END); note = tr(OPEN_END_NOTE);
		case 1: frames = tr(ONE_FRAME);
		default: frames = say(BEST_OF, *best_of); note = say(FIRST_TO, *best_of / 2 + 1);
	}
	ui.bold(frames, X + 260, note.len ? 962 : 980, 44, TEXT, CENTRE, 256);
	ui.medium(note, X + 260, 1010, 30, TEXT_2, CENTRE, 256);

	if (self.match.running && self.match.now.phase != MATCH_OVER && self.match.can_undo())
	{
		self.heading(say(ENDS_MATCH, self.name(0), self.name(1)), RIGHT_X, 724, RIGHT_W);
		self.heading(tr(ENDS_MATCH_2), RIGHT_X, 772, RIGHT_W);
	}
	if (ui.button(Id.START, { RIGHT_X, 824, RIGHT_W, 216 }, tr(START_MATCH), 60, PRIMARY, key: gfx::KEY_ENTER)) self.start_match();
}

<* The reds as they are set up, as a sign for their number. *>
fn void Ui.small_triangle(&self, float x, float y, int reds)
{
	const float R = 7;
	int rows = 0;
	for (int n = reds; n > 0; n -= rows) rows++;
	float top = y - (float)(rows - 1) * R * 0.9f;
	for (int row = 0; row < rows; row++)
	{
		for (int i = 0; i <= row; i++)
		{
			self.draw.circle(x + ((float)i - (float)row * 0.5f) * 2.08f * R, top + (float)row * R * 1.8f, R, BALL_COLORS[1].base);
		}
	}
}
