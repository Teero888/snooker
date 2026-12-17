module snooker::match_test;
import snooker::rules, snooker::match, std::collections::list, std::os::env, std::io;

fn void started(Match* m)
{
	m.init();
	m.start({ .reds = 15, .best_of = 3, .first = 1 }, "Ann", "Jörg B.");
	m.play({ .kind = START })!!;
}

fn void pot(Match* m, Ball ball) => m.play({ .kind = POT, .ball = ball })!!;

fn void undo_and_redo() @test
{
	Match m;
	started(&m);
	defer m.free();
	pot(&m, RED);
	pot(&m, BLACK);
	assert(m.now.score[1] == 8);
	Action a = m.undo()!!;
	assert(a.kind == POT && a.ball == BLACK);
	assert(m.now.score[1] == 1 && m.now.on == COLOUR && m.can_redo());
	m.redo()!!;
	assert(m.now.score[1] == 8 && !m.can_redo());
	m.undo()!!;
	pot(&m, BLUE);
	assert(m.now.score[1] == 6 && !m.can_redo(), "a new action ends the redo");
	while (m.can_undo()) m.undo()!!;
	assert(m.now.phase == RACKED && m.now.score[1] == 0);
	assert(!@ok(m.undo()));
}

fn void refused_actions_are_not_logged() @test
{
	Match m;
	started(&m);
	defer m.free();
	assert(!@ok(m.play({ .kind = POT, .ball = BLACK })));
	assert(m.log.len() == 1);
}

<* Every kind of action survives writing and reading. *>
fn void text_round_trip() @test => @pool()
{
	Match m;
	started(&m);
	defer m.free();
	pot(&m, RED);
	m.play({ .kind = EXTRA_RED })!!;
	pot(&m, PINK);
	m.play({ .kind = PENALTY, .points = 5 })!!;
	m.play({ .kind = FOUL, .points = 6, .reds = 2, .after = FREE_BALL })!!;
	pot(&m, GREEN);
	m.play({ .kind = END_TURN })!!;
	m.play({ .kind = FOUL, .points = 4, .after = REPLACED })!!;
	m.play({ .kind = FOUL, .points = 4, .after = PLAY_AGAIN })!!;
	m.play({ .kind = RERACK })!!;
	m.play({ .kind = START })!!;
	m.play({ .kind = CONCEDE, .player = 0 })!!;
	m.play({ .kind = NEXT })!!;
	String text = m.to_text();
	Match r;
	r.init();
	defer r.free();
	r.parse(text)!!;
	assert(r.to_text() == text, "%s", r.to_text());
	assert(r.log.len() == m.log.len());
	assert(r.names[0] == "Ann" && r.names[1] == "Jörg B.");
	assert(r.now.frame == 2 && r.now.frames[1] == 1 && r.now.breaker == 0 && r.now.best_break[1] == 8);
}

fn void damaged_files() @test => @pool()
{
	Match m;
	m.init();
	defer m.free();
	assert(!@ok(m.parse("")));
	assert(!@ok(m.parse("something else\nlog\n")));
	assert(!@ok(m.parse("snooker-match 1\nreds 99\nlog\n")));
	assert(!@ok(m.parse("snooker-match 1\nreds 15\n")), "cut off before the log");
	assert(!m.running);
	// What comes before the damage is kept.
	m.parse("snooker-match 1\nname1 Ann\nname2 Ben\nreds 15\nbest_of 3\nfirst 0\nlog\nstart\npot 1\npot 7\npo")!!;
	assert(m.running && m.log.len() == 3 && m.now.score[0] == 8);
	m.parse("snooker-match 1\nreds 15\nbest_of 3\nfirst 0\nlog\nstart\npot 7\npot 1\n")!!;
	assert(m.log.len() == 1 && m.now.phase == PLAYING, "an impossible entry ends the log");
	m.parse("snooker-match 1\nreds 15\nbest_of 3\nfirst 0\nlog\nstart\npot 200\nfoul 4 0\n")!!;
	assert(m.log.len() == 1);
}

fn void names_latest_first() @test
{
	List{String} names;
	names.init(mem);
	defer
	{
		foreach (n : names) free(n);
		names.free();
	}
	match::remember_name(&names, "Ann");
	match::remember_name(&names, "Ben");
	match::remember_name(&names, "Ann");
	assert(names.len() == 2 && names[0] == "Ann" && names[1] == "Ben");
	match::remember_name(&names, names[1]);
	assert(names.len() == 2 && names[0] == "Ben");
}

<* Plays thousands of random entries, possible and impossible ones, and checks what must always hold. *>
fn void random_play() @test => @pool()
{
	uint seed = 12345;
	Match m;
	m.init();
	defer m.free();
	for (int round = 0; round < 60; round++)
	{
		int[3] sets = { 15, 10, 6 };
		m.start({ .reds = sets[round % 3], .best_of = round % 2 ? 0 : 5, .first = round % 2 }, "A", "B");
		for (int i = 0; i < 400; i++)
		{
			seed = seed * 1103515245 + 12345;
			uint r = seed >> 8;
			Action a = {
				// Pots come up more often than the rest, so that frames get somewhere.
				.kind = r % 3 ? ActionKind.POT : ActionKind::from_ordinal((char)((r >> 2) % 11)),
				.ball = rules::ball_of((int)((r >> 6) % 8)),
				.points = (char)((r >> 9) % 9),
				.reds = (char)((r >> 13) % 3),
				.after = AfterFoul::from_ordinal((char)((r >> 15) % 5)),
				.player = (char)((r >> 18) % 3),
			};
			State before = m.now;
			if (catch m.play(a))
			{
				assert(m.now.score == before.score && m.now.phase == before.phase && m.now.reds == before.reds);
				continue;
			}
			State* s = &m.now;
			assert(s.reds >= 0 && s.reds <= s.config.reds);
			assert(s.on != RED || s.reds > 0 || s.phase == FRAME_OVER, "no red to play at");
			assert(s.remaining() <= s.config.reds * 8 + 27 + 8);
			assert(s.break_points <= s.config.reds * 8 + 27 + 8);
			assert(s.frames[0] + s.frames[1] == s.frame - (s.phase == FRAME_OVER || s.phase == MATCH_OVER ? 0 : 1));
			if (s.phase == FRAME_OVER && (s.reason == BLACK || s.reason == RESPOT)) assert(s.score[0] != s.score[1]);
			if (s.phase == PLAYING)
			{
				int possible = 0;
				for (int v = 1; v <= 7; v++) if (s.can_pot(rules::ball_of(v))) possible++;
				assert(possible > 0, "a player at the table can always pot something");
			}
			// Taking it back leads to the state before, and doing it again to the one after.
			if (i % 16 == 0)
			{
				State after = m.now;
				m.undo()!!;
				assert(m.now.score == before.score && m.now.on == before.on && m.now.striker == before.striker && m.now.frames == before.frames);
				m.redo()!!;
				assert(m.now.score == after.score && m.now.on == after.on && m.now.striker == after.striker);
			}
		}
		Match copy;
		copy.init();
		copy.parse(m.to_text())!!;
		assert(copy.log.len() == m.log.len() && copy.now.score == m.now.score && copy.now.frames == m.now.frames && copy.now.phase == m.now.phase);
		copy.free();
	}
}

extern fn CInt getpid() @local;

fn void settings_are_kept() @test => @pool()
{
	String old = env::tget_var("XDG_DATA_HOME") ?? "";
	String dir = string::tformat("%s/snooker-test-%d", (String)path::temp_directory(tmem)!!, (int)getpid());
	env::set_var("XDG_DATA_HOME", dir);
	defer
	{
		(void)path::rmtree(path::tnew(dir)!!);
		if (old.len) { env::set_var("XDG_DATA_HOME", old); } else { env::clear_var("XDG_DATA_HOME"); }
	}
	assert(!@ok(match::load_setting("language")));
	match::save_setting("language", "de")!!;
	match::save_setting("other", "with a space")!!;
	match::save_setting("language", "en")!!;
	assert(match::load_setting("language")!! == "en");
	assert(match::load_setting("other")!! == "with a space");
}
