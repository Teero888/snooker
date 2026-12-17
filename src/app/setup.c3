<* The screen before a match, and the keyboard on the screen for the names. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match, std::collections::list;

const int[3] RED_CHOICES = { 15, 10, 6 };
const int MAX_BEST_OF = 35;

fn void App.setup_strip(&self)
{
	self.ui.draw.band(0, STRIP_H, PAGE);
	self.ui.bold(tr(NEW_MATCH), LEFT_X, 48, 44, TEXT);
	if (self.dialog == NONE) self.language_buttons(1272, 16, 184, 64, 192, 30);
	self.menu_button();
}

<* The board before the match: the names, and who breaks off. *>
fn void App.setup_board(&self)
{
	Ui* ui = &self.ui;
	for (int i = 0; i < 2; i++)
	{
		bool first = self.config.first == i;
		float x = (float)i * HALF + LEFT_X;
		self.field(i, first ? CLOTH : FIELD);
		ui.bold(shown_name(self.names[i]), x, 268, 112, TEXT, width: 864);
		if (first)
		{
			ui.draw.circle(x + 18, 372, 18, BALL_COLORS[0].base);
			ui.medium(tr(BREAKS_OFF), x + 56, 372, 44, TEXT_2_CLOTH);
		}
		if (self.dialog != NONE) continue;
		if (ui.button(ID_NAME + i, { x, 472, 320, 96 }, tr(CHANGE_NAME), 36, first ? Kind.ON_CLOTH : Kind.PLAIN)) self.edit_name(i);
	}
}

fn void App.setup_desk(&self)
{
	Ui* ui = &self.ui;
	self.heading(tr(THE_BREAK_OFF), LEFT_X, 656, 500);
	for (int i = 0; i < 2; i++)
	{
		if (ui.option(ID_BREAKER + i, { LEFT_X + (float)i * 370, 688, 352, 120 }, shown_name(self.names[i]), 36, self.config.first == i))
		{
			self.config.first = i;
			self.lots = -1;
		}
	}
	if (ui.button(ID_LOTS, { 788, 688, 352, 120 }, tr(DRAW_LOTS), 36))
	{
		self.lots = draw_lots();
		self.config.first = self.lots;
	}
	if (self.lots >= 0) ui.medium(say(WON_THE_DRAW, shown_name(self.names[self.lots])), LEFT_END, 656, 34, TEXT, RIGHT);

	self.heading(tr(REDS), LEFT_X, 888, 500);
	foreach (i, reds : RED_CHOICES)
	{
		Rect r = { LEFT_X + (float)i * 176, 920, 168, 120 };
		int id = ID_REDS + (int)i;
		if (ui.clicked(id, r)) self.config.reds = reds;
		Kind kind = self.config.reds == reds ? Kind.CHOSEN : Kind.PLAIN;
		ui.draw.rounded(r, RADIUS, ui.fill(id, kind.normal, kind.hover, kind.pressed));
		ui.small_triangle(r.x + 50, r.cy(), reds);
		ui.bold(string::tformat("%d", reds), r.x + 132, r.cy(), 44, TEXT, CENTRE);
	}

	const float X = 620;
	self.heading(tr(FRAMES), X, 888, 500);
	int* best_of = &self.config.best_of;
	if (ui.button(ID_FRAMES_LESS, { X, 920, 120, 120 }, "−", 52, enabled: *best_of > 0)) *best_of = *best_of <= 1 ? 0 : *best_of - 2;
	if (ui.button(ID_FRAMES_MORE, { X + 400, 920, 120, 120 }, "+", 52, enabled: *best_of < MAX_BEST_OF)) *best_of = *best_of == 0 ? 1 : *best_of + 2;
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

	if (self.match.running && ui.button(ID_BACK, { RIGHT_X, 688, RIGHT_W, 120 }, tr(BACK_TO_MATCH), 40)) self.screen = GAME;
	if (ui.button(ID_START, { RIGHT_X, 824, RIGHT_W, 216 }, tr(START_MATCH), 60, PRIMARY)) self.start_match();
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

// ---------------------------------------------------------------------------------------------
// Names

// The keyboard of each language: its rows of keys, as capitals and as small letters.
const String[5][2] KEYS_UPPER = {
	{ "1234567890", "QWERTYUIOP", "ASDFGHJKL'", "ZXCVBNM.-", "ÄÖÜÉÈÑÇØÅÆ" },
	{ "1234567890", "QWERTZUIOP", "ASDFGHJKL'", "YXCVBNM.-", "ÄÖÜßÉÈÑÇØÅ" },
};
const String[5][2] KEYS_LOWER = {
	{ "1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm.-", "äöüéèñçøåæ" },
	{ "1234567890", "qwertzuiop", "asdfghjkl'", "yxcvbnm.-", "äöüßéèñçøå" },
};

fn void App.edit_name(&self, int player)
{
	self.editing = player;
	self.edit_len = 0;
	self.shift = true;
	if (!is_default_name(self.names[player])) self.type_text(self.names[player]);
	self.window.want_text(true);
	self.open_dialog(NAME);
}

fn String App.edit_text(&self) => (String)self.edit[:self.edit_len];

<* Adds characters as far as there is room. Capitals are only suggested at the start of a word. *>
fn void App.type_text(&self, String s)
{
	for (sz i = 0; i < s.len;)
	{
		sz start = i;
		uint c = gfx::next_char(s, &i);
		if (c < ' ' || c == 0xFFFD || c == 0x7f) continue;
		if (self.edit_text().utf8_codepoints() >= match::MAX_NAME) return;
		if (self.edit_len + (i - start) > NAME_BYTES) return;
		if (c == ' ' && self.edit_len == 0) continue;
		self.edit[self.edit_len : i - start] = s[start : i - start];
		self.edit_len += (int)(i - start);
		self.shift = c == ' ' || c == '-';
	}
}

fn void App.erase_character(&self)
{
	while (self.edit_len > 0)
	{
		self.edit_len--;
		if ((self.edit[self.edit_len] & 0xC0) != 0x80) break; // the first byte of a character
	}
	if (self.edit_len == 0) self.shift = true;
}

fn void App.finish_name(&self, String name)
{
	name = name.trim();
	if (name.len == 0) name = self.editing == 0 ? Text.PLAYER_1.en : Text.PLAYER_2.en;
	self.set_name(self.editing, name);
	self.close_dialog();
}

<* A page of its own: the whole screen is the keyboard. *>
fn void App.name_page(&self)
{
	const float KEY_W = 168;
	const float KEY_H = 96;
	const float STEP_X = 184;
	const float STEP_Y = 112;
	Ui* ui = &self.ui;
	Input* in = &ui.input;
	if (in.text_len) self.type_text((String)in.text[:in.text_len]);
	if (in.backspace) self.erase_character();
	if (in.enter)
	{
		self.finish_name(self.edit_text());
		return;
	}

	ui.bold(tr(self.editing == 0 ? Text.FIRST_PLAYER : Text.SECOND_PLAYER), LEFT_X, 48, 44, TEXT);
	if (ui.button(ID_FORM_CLOSE, { 1672, 16, 200, 64 }, tr(CANCEL), 32))
	{
		self.close_dialog();
		return;
	}
	ui.draw.band(STRIP_H, 160, FIELD);
	float w = ui.bold(self.edit_text(), LEFT_X, 176, 96, TEXT);
	// A space at the end has no shape of its own, but the caret has to move.
	ui.draw.rect({ LEFT_X + w + (w > 0 ? 8.0f : 0.0f), 128, 4, 96 }, TEXT);
	if (self.edit_len == 0) ui.bold(tr(NAME), LEFT_X + 24, 176, 96, TEXT_OFF);

	// Names used before, as many as fit in one row
	float x = LEFT_X;
	foreach (i, name : self.known_names)
	{
		float bw = max(ui.fonts.bold.width(name, 34) + 56, 140.0f);
		if (x + bw > RIGHT_END) break;
		if (ui.button(ID_KNOWN + (int)i, { x, 280, bw, 80 }, name, 34))
		{
			self.finish_name(name);
			return;
		}
		x += bw + 16;
	}

	int id = ID_KEY;
	for (int row = 0; row < 5; row++)
	{
		String keys = self.shift ? KEYS_UPPER[language.ordinal][row] : KEYS_LOWER[language.ordinal][row];
		float kx = LEFT_X + (row == 3 ? STEP_X * 0.5f : 0);
		for (sz i = 0; i < keys.len;)
		{
			sz start = i;
			gfx::next_char(keys, &i);
			String key = keys[start : i - start];
			if (ui.button(id++, { kx, 384 + (float)row * STEP_Y, KEY_W, KEY_H }, key, 44)) self.type_text(key);
			kx += STEP_X;
		}
	}
	const float Y = 944;
	if (ui.option(ID_KEY_SHIFT, { LEFT_X, Y, 260, KEY_H }, tr(SHIFT), 36, self.shift)) self.shift = !self.shift;
	if (ui.button(ID_KEY_SPACE, { 324, Y, 704, KEY_H }, tr(SPACE), 36)) self.type_text(" ");
	if (ui.button(ID_KEY_BACKSPACE, { 1044, Y, 260, KEY_H }, tr(DELETE), 36)) self.erase_character();
	if (ui.button(ID_KEY_CLEAR, { 1320, Y, 212, KEY_H }, tr(CLEAR), 36))
	{
		self.edit_len = 0;
		self.shift = true;
	}
	if (ui.button(ID_KEY_DONE, { 1548, Y, 324, KEY_H }, tr(DONE), 44, PRIMARY)) self.finish_name(self.edit_text());
}
