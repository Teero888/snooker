<* The keyboard on the screen, for the name of a player. *>
module snooker::app;
import snooker::gfx, snooker::match, snooker::store;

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
	self.edit_len = 0;
	self.shift = true;
	if (rename != match::GUEST) self.type_text(self.store.profiles[rename].name);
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
		if (self.edit_text().utf8_codepoints() >= store::MAX_NAME) return;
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
	Input* in = &ui.input;
	if (in.text_len) self.type_text((String)in.text[:in.text_len]);

	ui.bold(tr(self.renaming == match::GUEST ? Text.NEW_PLAYER : Text.RENAME), LEFT_X, 48, 44, TEXT);
	if (ui.button(Id.FORM_CLOSE, STRIP_BUTTON, tr(CANCEL), 32, key: gfx::KEY_ESCAPE))
	{
		self.window.want_text(false);
		self.open_dialog(self.side >= 0 ? Dialog.CHOOSE : Dialog.NONE);
		return;
	}
	ui.draw.band(STRIP_H, 160, FIELD);
	float w = ui.bold(self.edit_text(), LEFT_X, 176, 96, TEXT);
	// A space at the end has no shape of its own, but the caret has to move.
	ui.draw.rect({ LEFT_X + w + (w > 0 ? 8.0f : 0.0f), 128, 4, 96 }, TEXT);
	if (self.edit_len == 0) ui.bold(tr(NAME), LEFT_X + 24, 176, 96, TEXT_OFF);

	String name = self.edit_text().trim();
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
	if (ui.button(Id.BACKSPACE, { 1044, Y, 260, KEY_H }, tr(DELETE), 36, key: gfx::KEY_BACKSPACE)) self.erase_character();
	if (ui.button(Id.CLEAR, { 1320, Y, 212, KEY_H }, tr(CLEAR), 36))
	{
		self.edit_len = 0;
		self.shift = true;
	}
	if (ui.button(Id.DONE, { 1548, Y, 324, KEY_H }, tr(DONE), 44, PRIMARY, enabled: good, key: gfx::KEY_ENTER)) self.finish_name(name);
}
