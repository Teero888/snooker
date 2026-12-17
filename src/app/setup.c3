<* The screen before a match, and the keyboard on the screen for the names. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match, std::collections::list;

const int[3] RED_CHOICES = { 15, 10, 6 };
const int MAX_BEST_OF = 35;

fn void App.setup_screen(&self)
{
	Ui* ui = &self.ui;
	Fonts* f = &ui.fonts;
	const float X = 80;
	const float W = 820;
	ui.text(&f.display, "New match", X, 96, 92, IVORY);

	ui.caption("PLAYERS", X, 186);
	for (int i = 0; i < 2; i++)
	{
		Rect r = { X + (float)i * 420, 210, 400, 124 };
		if (ui.clicked(ID_NAME + i, r)) self.edit_name(i);
		Rect b = ui.face(ID_NAME + i, r, GREY_TOP, GREY_BOTTOM);
		ui.text(&f.display, self.names[i], b.cx(), b.cy() - 16, f.display.fit(self.names[i], 60, b.w - 40), IVORY, CENTRE);
		ui.text(&f.text, "change name", b.cx(), b.cy() + 36, 22, MUTED, CENTRE);
	}

	ui.caption("BREAKS OFF", X, 382);
	for (int i = 0; i < 2; i++)
	{
		if (ui.choice(ID_BREAKER + i, { X + (float)i * 282, 406, 266, 88 }, self.names[i], self.config.first == i))
		{
			self.config.first = i;
			self.lots = -1;
		}
	}
	if (ui.button(ID_LOTS, { X + 564, 406, 256, 88 }, "Draw lots", size: 30))
	{
		self.lots = draw_lots();
		self.config.first = self.lots;
	}
	if (self.lots >= 0)
	{
		ui.text(&f.text, string::tformat("%s won the draw", self.names[self.lots]), X + W, 382, 24, GOLD, RIGHT);
	}

	ui.caption("REDS", X, 542);
	foreach (i, reds : RED_CHOICES)
	{
		if (ui.choice(ID_REDS + (int)i, { X + (float)i * 282, 566, i < 2 ? 266.0f : 256.0f, 88 }, string::tformat("%d", reds), self.config.reds == reds))
		{
			self.config.reds = reds;
		}
	}

	ui.caption("FRAMES", X, 702);
	if (ui.button(ID_FRAMES_LESS, { X, 726, 120, 88 }, "−", enabled: self.config.best_of > 0, size: 52))
	{
		self.config.best_of = self.config.best_of <= 1 ? 0 : self.config.best_of - 2;
	}
	ui.draw.rounded({ X + 136, 726, W - 272, 88 }, 16, PANEL_BOTTOM);
	String frames;
	String note;
	switch (self.config.best_of)
	{
		case 0: frames = "Open end"; note = "frame after frame, no winner";
		case 1: frames = "1 frame"; note = "";
		default:
			frames = string::tformat("Best of %d", self.config.best_of);
			note = string::tformat("first to %d", self.config.best_of / 2 + 1);
	}
	ui.text(&f.label, frames, X + W * 0.5f, note.len ? 757 : 770, 38, IVORY, CENTRE);
	ui.text(&f.text, note, X + W * 0.5f, 794, 22, MUTED, CENTRE);
	if (ui.button(ID_FRAMES_MORE, { X + W - 120, 726, 120, 88 }, "+", enabled: self.config.best_of < MAX_BEST_OF, size: 52))
	{
		self.config.best_of = self.config.best_of == 0 ? 1 : self.config.best_of + 2;
	}

	bool back = self.match.running;
	if (ui.button(ID_START, { back ? X + 282 : X, 880, back ? W - 282 : W, 120 }, "Set up the table", GO, size: 44)) self.start_match();
	if (back && ui.button(ID_BACK, { X, 880, 266, 120 }, "Back", sub: "to the match", size: 34)) self.screen = GAME;

	TableView t = table_view(980, 260, 860);
	ui.table(&t, self.config.reds, YELLOW, true);
	int points = self.config.reds * 8 + rules::COLOURS_TOTAL;
	ui.text(&f.display, string::tformat("%d reds and 6 colours", self.config.reds), t.area.cx(), 800, 44, IVORY, CENTRE);
	ui.text(&f.text, string::tformat("%d points on the table", points), t.area.cx(), 850, 28, MUTED, CENTRE);
}

// ---------------------------------------------------------------------------------------------
// Names

const String[5] KEYS_UPPER = { "1234567890", "QWERTYUIOP", "ASDFGHJKL'", "ZXCVBNM.-", "ÄÖÜÉÈÑÇØÅÆ" };
const String[5] KEYS_LOWER = { "1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm.-", "äöüéèñçøåæ" };

fn void App.edit_name(&self, int player)
{
	self.editing = player;
	self.edit_len = 0;
	self.shift = true;
	if (!self.is_default_name(self.names[player])) self.type_text(self.names[player]);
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
		self.shift = c == ' ';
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
	if (name.len == 0) name = self.editing == 0 ? "Player 1" : "Player 2";
	self.set_name(self.editing, name);
	self.close_dialog();
}

fn void App.name_dialog(&self)
{
	Ui* ui = &self.ui;
	Fonts* f = &ui.fonts;
	Input* in = &ui.input;
	if (in.text_len) self.type_text((String)in.text[:in.text_len]);
	if (in.backspace) self.erase_character();
	if (in.enter)
	{
		self.finish_name(self.edit_text());
		return;
	}

	Rect card = { 260, 60, 1400, 960 };
	if (self.dialog_card(card, self.editing == 0 ? "First player" : "Second player")) return;
	const float X = 320;
	const float W = 1280;

	Rect field = { X, 168, W, 100 };
	ui.draw.rounded(field, 14, BG_BOTTOM);
	ui.draw.outline(field, 14, 3, GOLD);
	float w = ui.text(&f.display, self.edit_text(), field.x + 28, field.cy(), 64, IVORY);
	ui.draw.rect({ field.x + 32 + w, field.y + 22, 3, 56 }, GOLD);
	if (self.edit_len == 0) ui.text(&f.text, self.known_names.len() ? "Type a name, or choose one from below" : "Type a name", field.x + 52, field.cy(), 32, FAINT);

	// Names used before, as many as fit in one row
	float x = X;
	foreach (i, name : self.known_names)
	{
		float bw = max(f.label.width(name, 28) + 48, 120.0f);
		if (x + bw > X + W) break;
		if (ui.button(ID_KNOWN + (int)i, { x, 290, bw, 68 }, name, size: 28))
		{
			self.finish_name(name);
			return;
		}
		x += bw + 14;
	}

	const float KEY = 118;
	const float GAP = 11;
	int id = ID_KEY;
	for (int row = 0; row < 5; row++)
	{
		String keys = self.shift ? KEYS_UPPER[row] : KEYS_LOWER[row];
		float kx = X + (row == 3 ? (KEY + GAP) * 0.5f : 0);
		for (sz i = 0; i < keys.len;)
		{
			sz start = i;
			gfx::next_char(keys, &i);
			String key = keys[start : i - start];
			if (ui.button(id++, { kx, 382 + (float)row * 96, KEY, 84 }, key, size: 38)) self.type_text(key);
			kx += KEY + GAP;
		}
	}
	float y = 382 + 5 * 96 + 6;
	if (ui.choice(ID_KEY_SHIFT, { X, y, 190, 92 }, "Shift", self.shift, 32)) self.shift = !self.shift;
	if (ui.button(ID_KEY_SPACE, { X + 204, y, 430, 92 }, "Space", size: 32)) self.type_text(" ");
	if (ui.button(ID_KEY_BACKSPACE, { X + 648, y, 200, 92 }, "Delete", size: 32)) self.erase_character();
	if (ui.button(ID_KEY_CLEAR, { X + 862, y, 160, 92 }, "Clear", size: 32))
	{
		self.edit_len = 0;
		self.shift = true;
	}
	if (ui.button(ID_KEY_DONE, { X + 1036, y, 244, 92 }, "Done", GO, size: 36)) self.finish_name(self.edit_text());
}
