module snooker::text_test;
import snooker::app, snooker::gfx, std::collections::list;

<* The placeholders of a format in order, such as "sds". *>
fn String placeholders(String s)
{
	DString out;
	out.tinit();
	for (sz i = 0; i + 1 < s.len; i++)
	{
		if (s[i] != '%') continue;
		i++;
		out.append_char(s[i]);
	}
	return out.str_view();
}

fn void translations_take_the_same_values() @test => @pool()
{
	foreach (t : Text::values)
	{
		assert(t.en.len > 0 && t.de.len > 0, "%s is empty", t.description);
		assert(placeholders(t.en) == placeholders(t.de), "'%s' and '%s' differ in their placeholders", t.en, t.de);
	}
}

fn void fonts_have_every_character() @test
{
	Fonts fonts;
	fonts.init()!!;
	defer fonts.destroy();
	foreach (t : Text::values)
	{
		assert(fonts.can_show(t.en), "a character of '%s' is missing", t.en);
		assert(fonts.can_show(t.de), "a character of '%s' is missing", t.de);
	}
	char[*] keys = { gfx::KEY_LEFT, gfx::KEY_RIGHT, gfx::KEY_UP, gfx::KEY_DOWN, gfx::KEY_F11, gfx::KEY_BACKSPACE, gfx::KEY_TAB,
		gfx::KEY_ENTER, gfx::KEY_ESCAPE, '-', '+', '1', 'Z' };
	foreach (key : keys) assert(fonts.can_show(app::key_name(key)), "key %d", (int)key);
	for (int l = 0; l < 2; l++)
	{
		for (int row = 0; row < 5; row++)
		{
			assert(fonts.can_show(app::KEYS_UPPER[l][row]) && fonts.can_show(app::KEYS_LOWER[l][row]));
		}
	}
}

fn void language_codes() @test
{
	assert(app::language_by_code("de")!! == GERMAN);
	assert(!@ok(app::language_by_code("xx")));
}
