<* A line of text being written, with a caret and a selection. How it looks is up to the page (names.c3). *>
module snooker::app;
import snooker::gfx, snooker::store;

const int NAME_BYTES = 64;

struct TextEdit
{
	char[NAME_BYTES] bytes;
	int len;
	int caret;   // the byte it stands before
	int anchor;  // the other end of the selection; the same as the caret: nothing is selected
}

fn String TextEdit.text(&self) => (String)self.bytes[:self.len];
fn int TextEdit.first(&self) => min(self.caret, self.anchor);
fn int TextEdit.last(&self) => max(self.caret, self.anchor);
fn String TextEdit.selected(&self) => (String)self.bytes[self.first() : self.last() - self.first()];

<* What is between two words; "Anna-Lena" are two. *>
fn bool is_gap(char c) @private => c == ' ' || c == '-';

<* Whether the next character begins a word, and so should be a capital. *>
fn bool TextEdit.starts_word(&self) => self.first() == 0 || is_gap(self.bytes[self.first() - 1]);

<* The place one character, or one word, to the left. *>
fn int TextEdit.before(&self, int at, bool word = false)
{
	if (word)
	{
		while (at > 0 && is_gap(self.bytes[at - 1])) at--;
		while (at > 0 && !is_gap(self.bytes[at - 1])) at--;
		return at;
	}
	if (at > 0) at--;
	while (at > 0 && (self.bytes[at] & 0xC0) == 0x80) at--; // to the first byte of the character
	return at;
}

<* The place one character, or one word, to the right. *>
fn int TextEdit.after(&self, int at, bool word = false)
{
	if (word)
	{
		while (at < self.len && is_gap(self.bytes[at])) at++;
		while (at < self.len && !is_gap(self.bytes[at])) at++;
		return at;
	}
	if (at < self.len) at++;
	while (at < self.len && (self.bytes[at] & 0xC0) == 0x80) at++;
	return at;
}

<* Puts the caret somewhere; the selection goes there too, or away. *>
fn void TextEdit.move(&self, int to, bool select = false)
{
	self.caret = to;
	if (!select) self.anchor = to;
}

fn void TextEdit.select_all(&self)
{
	self.anchor = 0;
	self.caret = self.len;
}

fn void TextEdit.select_word(&self, int at)
{
	self.anchor = self.caret = at;
	while (self.anchor > 0 && !is_gap(self.bytes[self.anchor - 1])) self.anchor--;
	while (self.caret < self.len && !is_gap(self.bytes[self.caret])) self.caret++;
}

<* Takes out the bytes from one place to another; the caret stands where they were. *>
fn void TextEdit.erase(&self, int from, int to)
{
	for (int i = to; i < self.len; i++) self.bytes[from + i - to] = self.bytes[i];
	self.len -= to - from;
	self.move(from);
}

fn void TextEdit.erase_selected(&self) => self.erase(self.first(), self.last());

<* Writes at the caret, over the selection, as far as there is room. *>
fn void TextEdit.insert(&self, String s)
{
	for (sz i = 0; i < s.len;)
	{
		sz start = i;
		uint c = gfx::next_char(s, &i);
		if (c < ' ' || c == 0xFFFD || c == 0x7f) continue;
		self.erase_selected();
		if (c == ' ' && self.caret == 0) continue;
		int size = (int)(i - start);
		if (self.text().utf8_codepoints() >= store::MAX_NAME || self.len + size > NAME_BYTES) return;
		for (int k = self.len - 1; k >= self.caret; k--) self.bytes[k + size] = self.bytes[k];
		self.bytes[self.caret : size] = s[start : size];
		self.len += size;
		self.move(self.caret + size);
	}
}

<* One of the keys that move or erase; with word by whole words. False: the key is none of them. *>
fn bool TextEdit.press(&self, char key, bool word = false, bool select = false)
{
	bool selection = self.caret != self.anchor;
	switch (key)
	{
		// Without Shift, an arrow goes to that end of the selection.
		case gfx::KEY_LEFT: self.move(selection && !select && !word ? self.first() : self.before(self.caret, word), select);
		case gfx::KEY_RIGHT: self.move(selection && !select && !word ? self.last() : self.after(self.caret, word), select);
		case gfx::KEY_HOME: self.move(0, select);
		case gfx::KEY_END: self.move(self.len, select);
		case gfx::KEY_BACKSPACE:
			if (selection) { self.erase_selected(); } else { self.erase(self.before(self.caret, word), self.caret); }
		case gfx::KEY_DELETE:
			if (selection) { self.erase_selected(); } else { self.erase(self.caret, self.after(self.caret, word)); }
		default: return false;
	}
	return true;
}
