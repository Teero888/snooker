module snooker::match_test;
import snooker::rules, snooker::match, snooker::store, snooker::stats, std::collections::list;

fn void started(Match* m)
{
	m.init();
	m.start({ .reds = 15, .best_of = 3, .first = 1 }, { match::GUEST, match::GUEST });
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
	Action a = m.undo()!!.action;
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

fn void random_play() @test => @pool()
{
	uint seed = 12345;
	Match m;
	m.init();
	defer m.free();
	for (int round = 0; round < 1000; round++)
	{
		int[3] sets = { 15, 10, 6 };
		m.start({ .reds = sets[round % 3], .best_of = round % 2 ? 0 : 5, .first = round % 2 }, { 0, 1 }, 1_700_000_000);
		for (int i = 0; i < 400; i++)
		{
			seed = seed * 1103515245 + 12345;
			uint r = seed >> 8;
			Action a = {
				// Pots come up more often than the rest, so that frames get somewhere.
				.kind = r % 3 ? ActionKind.POT : ActionKind::from_ordinal((char)((r >> 2) % 12)),
				.ball = rules::ball_of((int)((r >> 6) % 8)),
				.points = (char)((r >> 9) % 9),
				.reds = (char)((r >> 13) % 3),
				.after = AfterFoul::from_ordinal((char)((r >> 15) % 7)),
				.player = (char)((r >> 18) % 3),
			};
			State before = m.now;
			if (catch m.play(a, 1_700_000_000 + (long)i * 20))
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
		// Written and read again it is the same match. That a next frame was set up is only kept once it has begun.
		while (m.now.phase == RACKED && m.can_undo() && m.log[^1].action.kind == NEXT) m.undo()!!;
		Store store;
		store.init();
		defer store.free();
		store.add_player("Ann", 0)!!;
		store.add_player("Ben", 0)!!;
		String text = store.match_text(&m);
		Match copy;
		copy.init();
		defer copy.free();
		store.read_match(&copy, text)!!;
		assert(copy.log.len() == m.log.len() && copy.now.score == m.now.score && copy.now.frames == m.now.frames && copy.now.phase == m.now.phase);
		for (sz i = 0; i < m.log.len(); i++)
		{
			Action x = m.log[i].action;
			Action y = copy.log[i].action;
			assert(x.kind == y.kind && (x.kind != POT || x.ball == y.ball));
			assert(x.kind != FOUL || (x.points == y.points && x.reds == y.reds && x.after == y.after));
			if (x.kind != NEXT && x.kind != EXTRA_RED) assert(m.log[i].time == copy.log[i].time);
		}
		assert(store.match_text(&copy) == text, "reading and writing changes nothing");
		// The statistics agree with the score.
		Stats ann = stats::of_player(&store, &copy, 0);
		Stats ben = stats::of_player(&store, &copy, 1);
		assert(ann.frames == ben.frames && ann.frames_won + ben.frames_won == ann.frames);
		assert(ann.frames_won == m.now.frames[0] && ann.frames == m.now.frames[0] + m.now.frames[1]);
		assert(ann.points_given == ben.points_received && ben.points_given == ann.points_received);
	}
}
