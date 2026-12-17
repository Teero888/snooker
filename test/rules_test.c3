module snooker::rules_test;
import snooker::rules;

fn State playing(int reds = 15, int best_of = 5)
{
	State s;
	s.init({ .reds = reds, .best_of = best_of, .first = 0 });
	s.apply({ .kind = START })!!;
	return s;
}

fn void State.do_pot(&s, Ball ball) => s.apply({ .kind = POT, .ball = ball })!!;
<* Concedes with a score at which that is allowed. *>
fn void State.do_concede(&s, char player)
{
	s.score[1 - player] = 200;
	s.apply({ .kind = CONCEDE, .player = player })!!;
}
fn void State.do_end(&s) => s.apply({ .kind = MISSED })!!;
fn void State.do_foul(&s, int points, AfterFoul after = OPPONENT, int reds = 0)
{
	s.apply({ .kind = FOUL, .points = (char)points, .reds = (char)reds, .after = after })!!;
}
fn bool State.refuses(&s, Action a)
{
	State before = *s;
	if (catch s.apply(a))
	{
		assert(before.score == s.score && before.reds == s.reds && before.striker == s.striker, "a refused action changed the state");
		return true;
	}
	return false;
}

<* Pots every red with a black, leaving yellow on. *>
fn void State.clear_reds(&s, Ball colour = BLACK)
{
	while (s.on != SEQUENCE)
	{
		s.do_pot(RED);
		s.do_pot(colour);
	}
}

fn void opening_position() @test
{
	State s;
	s.init({ .reds = 15, .best_of = 3, .first = 1 });
	assert(s.phase == RACKED);
	assert(s.reds == 15 && s.striker == 1);
	assert(s.remaining() == 147);
	assert(s.refuses({ .kind = POT, .ball = RED }), "nothing can be potted before the break-off");
}

fn void maximum_break() @test
{
	State s = playing();
	s.clear_reds();
	assert(s.score[0] == 120 && s.remaining() == 27);
	for (int v = 2; v <= 7; v++) s.do_pot(rules::ball_of(v));
	assert(s.score[0] == 147 && s.best_break[0] == 147);
	assert(s.phase == FRAME_OVER && s.winner == 0 && s.reason == BLACK);
	assert(s.pot_count == 36);
}

fn void reds_and_colours_alternate() @test
{
	State s = playing();
	for (int v = 2; v <= 7; v++) assert(!s.can_pot(rules::ball_of(v)), "a colour needs a red first");
	s.do_pot(RED);
	assert(!s.can_pot(RED));
	for (int v = 2; v <= 7; v++) assert(s.can_pot(rules::ball_of(v)));
	s.do_pot(BLUE);
	assert(s.can_pot(RED) && !s.can_pot(BLUE));
	assert(s.score[0] == 6 && s.reds == 14);
	s.do_end();
	assert(s.striker == 1 && s.break_points == 0 && s.on == RED && s.best_break[0] == 6);
}

fn void missed_colour_puts_red_on() @test
{
	State s = playing();
	s.do_pot(RED);
	s.do_end();
	assert(s.on == RED && s.reds == 14 && s.striker == 1);
}

fn void two_reds_in_one_stroke() @test
{
	State s = playing();
	assert(s.refuses({ .kind = EXTRA_RED }));
	s.do_pot(RED);
	s.apply({ .kind = EXTRA_RED })!!;
	assert(s.score[0] == 2 && s.reds == 13 && s.on == COLOUR);
	s.do_pot(PINK);
	assert(s.refuses({ .kind = EXTRA_RED }), "the colour was another stroke");
}

fn void last_red_then_any_colour_then_sequence() @test
{
	State s = playing(6);
	for (int i = 0; i < 5; i++) { s.do_pot(RED); s.do_pot(BLACK); }
	s.do_pot(RED);
	assert(s.on == COLOUR && s.reds == 0 && s.remaining() == 34);
	s.do_pot(YELLOW);
	assert(s.on == SEQUENCE && s.next == YELLOW, "the yellow after the last red is spotted again");
	s.do_pot(YELLOW);
	assert(s.next == GREEN && !s.can_pot(YELLOW) && !s.can_pot(BROWN));
}

fn void missing_the_colour_after_the_last_red() @test
{
	State s = playing(6);
	for (int i = 0; i < 5; i++) { s.do_pot(RED); s.do_pot(BLACK); }
	s.do_pot(RED);
	s.do_end();
	assert(s.on == SEQUENCE && s.next == YELLOW && s.striker == 1 && s.remaining() == 27);
}

fn void foul_scores_for_the_opponent() @test
{
	State s = playing();
	s.do_pot(RED);
	s.do_foul(7);
	assert(s.score[0] == 1 && s.score[1] == 7, "points made before the foul count, 3.10(e)");
	assert(s.striker == 1 && s.on == RED);
	assert(s.refuses({ .kind = FOUL, .points = 3 }));
	assert(s.refuses({ .kind = FOUL, .points = 8 }));
	assert(s.refuses({ .kind = FOUL, .points = 4, .reds = 15 }), "only 14 reds are left");
}

fn void reds_pocketed_in_a_foul_stay_down() @test
{
	State s = playing();
	s.do_foul(4, OPPONENT, 2);
	assert(s.reds == 13 && s.score[0] == 0 && s.score[1] == 4);
	State t = playing(6);
	t.do_foul(4, OPPONENT, 6);
	assert(t.on == SEQUENCE && t.next == YELLOW && t.remaining() == 27);
}

fn void minimum_penalty_is_the_ball_on() @test
{
	State s = playing(6);
	assert(s.min_penalty() == 4);
	s.clear_reds();
	assert(s.min_penalty() == 4);
	for (int v = 2; v <= 4; v++) s.do_pot(rules::ball_of(v));
	assert(s.next == BLUE && s.min_penalty() == 5);
	assert(s.refuses({ .kind = FOUL, .points = 4 }));
}

fn void play_again_from_where_the_balls_lie() @test
{
	State s = playing();
	s.do_pot(RED);
	s.do_foul(4, PLAY_AGAIN, 1);
	assert(s.striker == 0 && s.on == RED && s.reds == 13 && s.break_points == 0 && s.score[1] == 4);
}

fn void replaced_balls_keep_the_ball_on() @test
{
	State s = playing();
	s.do_pot(RED);
	s.do_foul(6, REPLACED, 1);
	assert(s.striker == 0 && s.on == COLOUR, "a colour of the striker's choice, 3.14(b)(iii)");
	assert(s.reds == 14, "a red that went down is replaced");
	assert(s.refuses({ .kind = EXTRA_RED }));
	s.do_pot(BLACK);
	assert(s.score[0] == 8 && s.break_points == 7 && s.misses == 0);
}

fn void three_misses() @test
{
	State s = playing();
	assert(s.refuses({ .kind = FOUL, .points = 4, .after = AWARD }));
	s.do_foul(4, REPLACED);
	assert(!s.miss_warning());
	s.do_foul(4, REPLACED);
	assert(s.miss_warning() && s.score[1] == 8);
	State t = s;
	t.do_foul(4, PLAY_AGAIN);
	assert(!t.miss_warning(), "playing from the position left ends the sequence, 3.14(d)(iii)");
	s.do_foul(4, AWARD);
	assert(s.phase == FRAME_OVER && s.winner == 1 && s.reason == MISSES && s.score[1] == 12);
}

fn void touching_a_ball_before_the_stroke_is_no_miss() @test
{
	State s = playing();
	s.do_pot(RED);
	s.do_foul(4, RESTORED, 1);
	assert(s.striker == 0 && s.on == COLOUR && s.reds == 14 && s.misses == 0 && s.score[1] == 4);
	s.do_foul(4, REPLACED);
	s.do_foul(4, REPLACED);
	s.do_foul(4, RESTORED);
	assert(s.misses == 2 && s.miss_warning(), "a warning stays in force when the balls are put back, 3.14(e)");
}

fn void five_misses_with_six_reds() @test
{
	State s = playing(6);
	for (int i = 0; i < 4; i++) s.do_foul(4, REPLACED);
	assert(!s.can_replace_miss() && s.refuses({ .kind = FOUL, .points = 4, .after = REPLACED }), "3.19(a)");
	s.do_foul(4, RESTORED);
	s.do_foul(4, PLAY_AGAIN);
	assert(s.misses == 0 && s.can_replace_miss(), "3.19(c)");
	State t = playing(15);
	for (int i = 0; i < 8; i++) t.do_foul(4, REPLACED);
	assert(t.misses == 8, "no such limit with fifteen reds");
}

fn void only_an_intentional_miss_when_penalty_points_are_needed() @test
{
	State s = playing(6); // 75 points on the table
	assert(!s.only_intentional_miss(7));
	s.score = { 0, 70 };
	assert(!s.only_intentional_miss(5) && s.only_intentional_miss(6), "because of this foul, 3.14(a)(i)");
	s.score = { 0, 76 };
	assert(s.only_intentional_miss(4), "already before it");
	s.do_foul(4, REPLACED);
	assert(!s.only_intentional_miss(4), "a second miss is called whatever the scores, 3.14(d)(i)");
}

fn void conceding() @test
{
	State s = playing(6);
	assert(s.refuses({ .kind = CONCEDE, .player = 0 }), "Section 4, Rule 2(b)");
	s.score = { 0, 75 };
	assert(s.refuses({ .kind = CONCEDE, .player = 0 }), "can still draw level");
	s.score = { 0, 76 };
	assert(s.refuses({ .kind = CONCEDE, .player = 2 }));
	s.apply({ .kind = CONCEDE, .player = 0 })!!;
	assert(s.phase == FRAME_OVER && s.winner == 1 && s.reason == CONCEDED);
}

fn void free_ball_as_a_red() @test
{
	State s = playing();
	s.do_foul(4, FREE_BALL);
	assert(s.free_ball && s.remaining() == 155);
	s.do_pot(BROWN);
	assert(s.score[1] == 5 && s.reds == 15 && s.on == COLOUR && !s.free_ball);
	s.apply({ .kind = EXTRA_RED })!!; // a red potted along with the free ball scores too, 3.12(e)
	assert(s.score[1] == 6 && s.reds == 14);
	s.do_pot(BLACK);
	assert(s.score[1] == 13 && s.on == RED);
}

fn void free_ball_in_the_colours() @test
{
	State s = playing(6);
	s.clear_reds();
	s.do_pot(YELLOW);
	s.do_foul(4, FREE_BALL);
	assert(s.next == GREEN && s.remaining() == 28);
	assert(!s.can_pot(YELLOW) && !s.can_pot(RED), "only balls still on the table");
	s.do_pot(BLACK);
	assert(s.score[1] == 7 && s.next == GREEN && !s.can_pot(BLACK), "counts as the green and is spotted again");
	s.do_pot(GREEN);
	assert(s.score[1] == 10 && s.next == BROWN);
}

fn void free_ball_is_void_when_the_offender_plays_again() @test
{
	State s = playing();
	s.do_foul(4, FREE_BALL);
	s.do_foul(4, REPLACED);
	assert(!s.free_ball && s.striker == 1 && s.on == RED);
	s.do_foul(4, FREE_BALL);
	s.do_end();
	assert(!s.free_ball);
}

<* Leaves only the black, with the given scores and player 0 at the table. *>
fn State on_the_black(int a, int b)
{
	State s = playing();
	s.reds = 0;
	s.on = SEQUENCE;
	s.next = BLACK;
	s.score = { a, b };
	return s;
}

fn void first_pot_or_foul_on_the_black_ends_the_frame() @test
{
	State s = on_the_black(50, 55);
	s.do_pot(BLACK);
	assert(s.phase == FRAME_OVER && s.winner == 0 && s.score[0] == 57);
	s = on_the_black(60, 55);
	s.do_foul(7);
	assert(s.phase == FRAME_OVER && s.winner == 1 && s.score[1] == 62);
	s = on_the_black(60, 55);
	s.do_end();
	assert(s.phase == PLAYING && s.striker == 1);
}

fn void respotted_black() @test
{
	State s = on_the_black(50, 57);
	s.do_pot(BLACK);
	assert(s.phase == DRAWING_LOTS && s.frames[0] == 0 && s.frames[1] == 0);
	assert(s.refuses({ .kind = MISSED }));
	s.apply({ .kind = DRAW, .player = 1 })!!;
	assert(s.phase == PLAYING && s.striker == 1 && s.remaining() == 7 && s.can_pot(BLACK));
	s.do_end();
	assert(s.phase == PLAYING && s.striker == 0);
	State t = s;
	t.apply({ .kind = RERACK })!!;
	assert(t.phase == PLAYING && t.striker == 1 && t.score[0] == 57, "only the black is spotted again, 3.17(d)");
	t = s;
	t.apply({ .kind = PENALTY, .points = 7 })!!;
	assert(t.phase == FRAME_OVER && t.winner == 0, "any infringement ends it, 3.4(b)(iv)");
	s.do_foul(7);
	assert(s.phase == FRAME_OVER && s.winner == 1 && s.reason == RESPOT);
	// A foul can level the scores as well.
	s = on_the_black(57, 50);
	s.do_foul(7);
	assert(s.phase == DRAWING_LOTS);
}

fn void more_than_seven_apart_on_the_black() @test
{
	State s = on_the_black(60, 52);
	assert(s.can_claim());
	State t = s;
	t.apply({ .kind = CLAIM })!!;
	assert(t.phase == FRAME_OVER && t.winner == 0 && t.reason == CLAIMED);
	s.do_end();
	assert(s.phase == FRAME_OVER && s.winner == 0 && s.reason == UNREACHABLE);
	s = on_the_black(60, 53);
	assert(!s.can_claim() && s.refuses({ .kind = CLAIM }));
	s.do_end();
	assert(s.phase == PLAYING, "seven behind can still draw level");
	// Potting the pink while too far behind.
	s = on_the_black(40, 60);
	s.next = PINK;
	s.do_pot(PINK);
	assert(s.phase == FRAME_OVER && s.winner == 1 && s.reason == UNREACHABLE);
}

fn void penalty_out_of_turn_leaves_the_turn_alone() @test
{
	State s = playing();
	s.do_pot(RED);
	s.apply({ .kind = PENALTY, .points = 4 })!!;
	assert(s.score[0] == 5 && s.striker == 0 && s.on == COLOUR && s.break_points == 1);
}

fn void snookers_required() @test
{
	State s = playing(6);
	s.clear_reds(); // 48 ahead with 27 left
	assert(s.points_short(1) == 21 && s.snookers_needed(1) == 6 && s.snookers_needed(0) == 0);
	s.score = { 27, 0 };
	assert(s.points_short(1) == 0, "can still draw level");
	s.score = { 28, 0 };
	assert(s.snookers_needed(1) == 1);
}

fn void match_over_several_frames() @test
{
	State s = playing(15, 3);
	s.do_concede(1);
	assert(s.phase == FRAME_OVER && s.frames[0] == 1 && s.reason == CONCEDED);
	s.apply({ .kind = NEXT })!!;
	assert(s.phase == RACKED && s.frame == 2 && s.breaker == 1 && s.striker == 1 && s.reds == 15, "the break-off alternates");
	s.apply({ .kind = START })!!;
	s.do_concede(0);
	s.apply({ .kind = NEXT })!!;
	assert(s.breaker == 0);
	s.apply({ .kind = START })!!;
	s.do_concede(1);
	assert(s.phase == MATCH_OVER && s.winner == 0 && s.frames[0] == 2 && s.history_count == 3);
	assert(s.refuses({ .kind = NEXT }));
}

fn void open_match_never_ends() @test
{
	State s = playing(15, 0);
	for (int i = 0; i < 120; i++)
	{
		s.do_concede(1);
		assert(s.phase == FRAME_OVER);
		s.apply({ .kind = NEXT })!!;
		s.apply({ .kind = START })!!;
	}
	assert(s.frames[0] == 120);
	s.do_concede(0);
	assert(s.history_count == rules::MAX_HISTORY, "only the latest frames are kept");
	assert(s.history[^1].score[1] == 200 && s.history[^1].winner == 1 && s.history[^2].winner == 0);
}

fn void stalemate() @test
{
	State s = playing();
	s.do_pot(RED);
	s.do_pot(BLACK);
	s.do_end();
	s.apply({ .kind = RERACK })!!;
	assert(s.phase == RACKED && s.score[0] == 0 && s.reds == 15 && s.striker == 0 && s.frame == 1);
}

<* A penalty for the other player comes after the stroke, so no more reds can belong to it. *>
fn void no_extra_red_after_a_penalty() @test
{
	State s;
	s.init({ .reds = 15, .best_of = 1 });
	s.apply({ .kind = START })!!;
	s.apply({ .kind = POT, .ball = RED })!!;
	assert(s.can_add_red());
	s.apply({ .kind = PENALTY, .points = 4 })!!;
	assert(!s.can_add_red() && !@ok(s.apply({ .kind = EXTRA_RED })));
	assert(s.score[s.striker] == 5 && s.on == COLOUR, "the turn goes on");
}
