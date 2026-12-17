module snooker::edit_test;
import snooker::app, snooker::gfx, snooker::store;

<* A line with the caret shown as '|', and a selection between '[' and ']' (the caret is at its end marked '|'). *>
fn String shown(TextEdit* e)
{
	String text = e.text();
	if (e.caret == e.anchor) return string::tformat("%s|%s", text[:e.caret], text[e.caret..]);
	String after = text[e.last()..];
	if (e.caret < e.anchor) return string::tformat("%s|%s]%s", text[:e.caret], e.selected(), after);
	return string::tformat("%s[%s|%s", text[:e.anchor], e.selected(), after);
}

fn void expect(TextEdit* e, String what)
{
	assert(shown(e) == what, "'%s' instead of '%s'", shown(e), what);
}

fn void writing_in_the_middle() @test => @pool()
{
	TextEdit e;
	e.insert("Jürg Mler");
	expect(&e, "Jürg Mler|");
	for (int i = 0; i < 3; i++) e.press(gfx::KEY_LEFT);
	e.insert("ü");
	expect(&e, "Jürg Mü|ler");
	e.press(gfx::KEY_HOME);
	e.insert(" "); // no space at the start
	e.press(gfx::KEY_RIGHT);
	e.press(gfx::KEY_RIGHT);
	expect(&e, "Jü|rg Müler");
	e.press(gfx::KEY_BACKSPACE);
	expect(&e, "J|rg Müler");
	e.press(gfx::KEY_DELETE);
	expect(&e, "J|g Müler");
	e.press(gfx::KEY_END);
	e.press(gfx::KEY_DELETE);
	e.press(gfx::KEY_RIGHT);
	expect(&e, "Jg Müler|");
	e.press(gfx::KEY_HOME);
	e.press(gfx::KEY_BACKSPACE);
	e.press(gfx::KEY_LEFT);
	expect(&e, "|Jg Müler");
	assert(!e.press('A') && !e.press(0));
}

fn void words() @test => @pool()
{
	TextEdit e;
	e.insert("Eva-Li Öz");
	e.press(gfx::KEY_LEFT, word: true);
	expect(&e, "Eva-Li |Öz");
	assert(e.starts_word());
	e.press(gfx::KEY_LEFT, word: true);
	expect(&e, "Eva-|Li Öz");
	e.press(gfx::KEY_RIGHT, word: true);
	expect(&e, "Eva-Li| Öz");
	assert(!e.starts_word());
	e.press(gfx::KEY_DELETE, word: true);
	expect(&e, "Eva-Li|");
	e.press(gfx::KEY_BACKSPACE, word: true);
	expect(&e, "Eva-|");
	e.insert("Maria");
	e.select_word(5);
	expect(&e, "Eva-[Maria|");
}

fn void selections() @test => @pool()
{
	TextEdit e;
	e.insert("Anna");
	e.press(gfx::KEY_LEFT, select: true);
	e.press(gfx::KEY_LEFT, select: true);
	expect(&e, "An|na]");
	e.press(gfx::KEY_RIGHT);
	expect(&e, "Anna|");
	e.press(gfx::KEY_HOME, select: true);
	e.press(gfx::KEY_RIGHT, select: true);
	expect(&e, "A|nna]");
	e.press(gfx::KEY_LEFT);
	expect(&e, "A|nna");
	e.press(gfx::KEY_END, select: true);
	expect(&e, "A[nna|");
	e.insert("\n"); // not a character: the selection stays
	expect(&e, "A[nna|");
	e.insert("xel");
	expect(&e, "Axel|");
	e.select_all();
	e.press(gfx::KEY_BACKSPACE);
	expect(&e, "|");
	assert(e.starts_word());
}

fn void no_more_than_fits() @test => @pool()
{
	TextEdit e;
	for (int i = 0; i < store::MAX_NAME + 5; i++) e.insert("ß");
	assert(e.text().utf8_codepoints() == store::MAX_NAME);
	e.press(gfx::KEY_HOME);
	e.insert("x");
	assert(e.text().utf8_codepoints() == store::MAX_NAME && e.caret == 0);
	// A selection makes room.
	e.press(gfx::KEY_RIGHT, select: true);
	e.insert("xy");
	assert(e.text().utf8_codepoints() == store::MAX_NAME && e.text().starts_with("xß"));
	// Four bytes each, up to the last byte there is
	e = {};
	for (int i = 0; i < store::MAX_NAME; i++) e.insert("😀");
	assert(e.len == app::NAME_BYTES);
}
