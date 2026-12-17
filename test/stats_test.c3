module snooker::stats_test;
import snooker::rules, snooker::match, snooker::store, snooker::stats, std::collections::list;

<* A short frame with six reds, worked out by hand: player 0 on the left. *>
fn void one_frame() @test
{
	Store store;
	store.init();
	defer store.free();
	Match m;
	m.init();
	defer m.free();
	m.start({ .reds = 6, .best_of = 1 }, { 0, 1 });
	long t = 1000;
	m.play({ .kind = START }, t)!!;
	m.play({ .kind = SAFETY }, t += 10)!!;                                   // 0
	m.play({ .kind = POT, .ball = RED }, t += 20)!!;                         // 1: break of 8
	m.play({ .kind = POT, .ball = BLACK }, t += 20)!!;
	m.play({ .kind = MISSED }, t += 20)!!;
	m.play({ .kind = FOUL, .points = 5, .after = REPLACED }, t += 30)!!;     // 0
	m.play({ .kind = FOUL, .points = 4, .after = FREE_BALL }, t += 30)!!;    // 0
	m.play({ .kind = POT, .ball = BLUE }, t += 10)!!;                        // 1: free ball, 1 point
	m.play({ .kind = PENALTY, .points = 4 }, t += 1)!!;                      // 0 gives 4 more, the break goes on
	for (int i = 0; i < 5; i++)
	{
		m.play({ .kind = POT, .ball = BLACK }, t += 10)!!;
		m.play({ .kind = POT, .ball = RED }, t += 10)!!;
	}
	m.play({ .kind = CONCEDE, .player = 0 }, t += 1000)!!;
	assert(m.now.phase == MATCH_OVER && m.now.score[0] == 0 && m.now.score[1] == 8 + 5 + 4 + 1 + 4 + 40);

	Stats one = stats::of_player(&store, &m, 1);
	assert(one.matches == 1 && one.matches_won == 1 && one.frames == 1 && one.frames_won == 1);
	assert(one.pots[1] == 6 && one.pots[5] == 1 && one.pots[7] == 6 && one.potted() == 13 && one.points == 49);
	assert(one.missed == 1 && one.pot_success() == 93 && one.safeties == 0);
	assert(one.visits == 2 && one.best_break == 41 && one.breaks[0] == 1 && one.breaks[1] == 1 && one.breaks[2] == 0);
	assert(one.points_received == 13 && one.fouls == 0);
	assert(one.strokes == 14 && one.stroke_time == 60 + 10 + 9 + 91, "%d %d", one.strokes, one.stroke_time);
	assert(one.frame_time == t - 1000);
	Stats zero = stats::of_player(&store, &m, 0);
	assert(zero.fouls == 3 && zero.misses == 1 && zero.points_given == 13 && zero.safeties == 1 && zero.potted() == 0);
	assert(zero.pot_success() == -1 && zero.matches_won == 0 && zero.frames == 1 && zero.best_break == 0);
	assert(stats::of_player(&store, &m, 1, 0).points == 49 && stats::of_player(&store, &m, 1, 5).frames == 0);
}

fn void a_stalemate_wipes_the_frame() @test
{
	Store store;
	store.init();
	defer store.free();
	Match m;
	m.init();
	defer m.free();
	m.start({ .reds = 15, .best_of = 3 }, { 0, 1 });
	m.play({ .kind = START })!!;
	m.play({ .kind = POT, .ball = RED })!!;
	m.play({ .kind = RERACK })!!;
	m.play({ .kind = START })!!;
	m.play({ .kind = POT, .ball = RED })!!;
	m.play({ .kind = POT, .ball = PINK })!!;
	Stats s = stats::of_player(&store, &m, 0);
	assert(s.points == 7 && s.potted() == 2 && s.visits == 1 && s.best_break == 7, "3.17(b)");
	assert(s.frames == 0 && s.matches == 0, "not finished");
}
