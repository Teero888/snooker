<* The keyboard on the screen, for the name of a player. *>
module snooker::app;
import snooker::gfx, snooker::match, snooker::store, std::math @norecurse;

// The keyboard of each language: its rows of keys, as capitals and as small letters.
const String[5][2] KEYS_UPPER = {
	{ "1234567890", "QWERTYUIOP", "ASDFGHJKL'", "ZXCVBNM.-", "ÄÖÜÉÈÑÇØÅÆ" },
	{ "1234567890", "QWERTZUIOP", "ASDFGHJKL'", "YXCVBNM.-", "ÄÖÜßÉÈÑÇØÅ" },
};
const String[5][2] KEYS_LOWER = {
	{ "1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm.-", "äöüéèñçøåæ" },
	{ "1234567890", "qwertzuiop", "asdfghjkl'", "yxcvbnm.-", "äöüßéèñçøå" },
};

<*
 Asks for the name of a new player, or another one for the player to rename. A new player takes the side that was being
 chosen for; with -1 only the list of players gets longer.
*>
fn void App.edit_name(&self, int side, int rename = match::GUEST)
{
	self.side = side;
	self.renaming = rename;
	self.edit = {};
	if (rename != match::GUEST) self.edit.insert(self.store.profiles[rename].name);
	self.shift = self.edit.starts_word();
	self.window.want_text(true);
	self.open_dialog(NAME);
}

<* Writes at the caret. Capitals are only suggested at the start of a word. *>
fn void App.type_text(&self, String s)
{
	self.edit.insert(s);
	self.shift = self.edit.starts_word();
}

fn void App.press_edit_key(&self, char key, bool word = false, bool select = false)
{
	if (self.edit.press(key, word, select)) self.shift = self.edit.starts_word();
}

const Rect NAME_LINE = { 0, STRIP_H, gfx::PAGE_W, 160 };
const float NAME_SIZE = 96;

<* Where a character of the name begins on the screen, or its last one ends. *>
fn float App.edit_x(&self, int at)
{
	Font* font = &self.ui.fonts.bold;
	String text = self.edit.text();
	// Up to the next character and back, because the two may be set closer together.
	int next = self.edit.after(at);
	return LEFT_X + font.width(text[:next], NAME_SIZE) - font.width(text[at : next - at], NAME_SIZE);
}

<* The place between two characters that is nearest to the mouse. *>
fn int App.edit_place(&self, float x)
{
	int best = 0;
	for (int at = 0; at < self.edit.len;)
	{
		at = self.edit.after(at);
		if (math::abs(self.edit_x(at) - x) < math::abs(self.edit_x(best) - x)) best = at;
	}
	return best;
}

<* What was typed, and the mouse and the keys in the line with the name. *>
fn void App.edit_input(&self)
{
	Ui* ui = &self.ui;
	Input* in = &ui.input;
	TextEdit* edit = &self.edit;
	if (in.text_len) self.type_text((String)in.text[:in.text_len]);
	// Backspace is on a button.
	if (in.key != gfx::KEY_BACKSPACE) self.press_edit_key(in.key, select: in.shift);
	switch (in.ctrl_key)
	{
		case 'A':
			edit.select_all();
			self.shift = true;
		case 'C':
		case 'X':
			if (!edit.selected().len) break;
			gfx::set_clipboard(edit.selected());
			if (in.ctrl_key == 'X') self.press_edit_key(gfx::KEY_DELETE);
		case 'V': self.type_text(gfx::clipboard());
		default: self.press_edit_key(in.ctrl_key, true, in.shift);
	}
	if (in.pressed && !ui.guarded && NAME_LINE.contains(in.x, in.y))
	{
		int at = self.edit_place(in.x);
		switch (in.clicks)
		{
			case 0:
			case 1:
				edit.move(at, in.shift);
				ui.held = Id.NAME_LINE;
			case 2: edit.select_word(at);
			default: edit.select_all();
		}
		self.shift = edit.starts_word();
	}
	else if (ui.held == Id.NAME_LINE)
	{
		edit.move(self.edit_place(in.x), true);
		self.shift = edit.starts_word();
	}
}

<* The name as it is now, with what is selected and the caret. *>
fn void App.edit_line(&self)
{
	Ui* ui = &self.ui;
	TextEdit* edit = &self.edit;
	const float MIDDLE = NAME_LINE.y + NAME_LINE.h * 0.5f;
	ui.draw.band(NAME_LINE.y, NAME_LINE.h, FIELD);
	float from = self.edit_x(edit.first());
	ui.draw.rect({ from, MIDDLE - 48, self.edit_x(edit.last()) - from, 96 }, LINE);
	ui.bold(edit.text(), LEFT_X, MIDDLE, NAME_SIZE, TEXT);
	float caret = self.edit_x(edit.caret);
	ui.draw.rect({ caret - 5, MIDDLE - 54, 10, 108 }, FIELD); // keeps it apart from the letters
	ui.draw.rect({ caret - 2, MIDDLE - 54, 4, 108 }, TEXT);
	if (edit.len == 0) ui.bold(tr(NAME), LEFT_X + 24, MIDDLE, NAME_SIZE, TEXT_OFF);
}

fn void App.finish_name(&self, String name)
{
	if (self.renaming != match::GUEST)
	{
		self.store.rename_player(self.renaming, name)!!;
	}
	else
	{
		int player = self.store.add_player(name, match::now())!!;
		if (self.side >= 0) { self.choose(player); } else { self.select_player(player); }
	}
	self.save_players();
	self.window.want_text(false);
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
	self.edit_input();

	ui.bold(tr(self.renaming == match::GUEST ? Text.NEW_PLAYER : Text.RENAME), LEFT_X, 48, 44, TEXT);
	if (ui.button(Id.FORM_CLOSE, STRIP_BUTTON, tr(CANCEL), 32, key: gfx::KEY_ESCAPE))
	{
		self.window.want_text(false);
		self.open_dialog(self.side >= 0 ? Dialog.CHOOSE : Dialog.NONE);
		return;
	}
	self.edit_line();

	String name = self.edit.text().trim();
	bool good = self.store.name_is_free(name, except: self.renaming);
	if (name.len && !good) ui.medium(tr(NAME_TAKEN), LEFT_X, 320, 34, WARNING);

	int id = Id.LETTER;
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
	if (ui.option(Id.SHIFT, { LEFT_X, Y, 260, KEY_H }, tr(SHIFT), 36, self.shift)) self.shift = !self.shift;
	if (ui.button(Id.SPACE, { 324, Y, 704, KEY_H }, tr(SPACE), 36)) self.type_text(" ");
	if (ui.button(Id.BACKSPACE, { 1044, Y, 260, KEY_H }, tr(DELETE), 36, key: gfx::KEY_BACKSPACE)) self.press_edit_key(gfx::KEY_BACKSPACE);
	if (ui.button(Id.CLEAR, { 1320, Y, 212, KEY_H }, tr(CLEAR), 36))
	{
		self.edit = {};
		self.shift = true;
	}
	if (ui.button(Id.DONE, { 1548, Y, 324, KEY_H }, tr(DONE), 44, PRIMARY, enabled: good, key: gfx::KEY_ENTER)) self.finish_name(name);
}
