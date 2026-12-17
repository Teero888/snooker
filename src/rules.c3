<*
 The rules of snooker: what may be scored next, and what every event at the table does to the frame and the match.

 Follows the WPBSA rulebook 2024-25; comments such as "3.12(e)" name Section 3, Rule 12(e). This module knows nothing
 about graphics, files or the mouse. A match is a Config plus a list of Actions: State.apply() folds one action into
 the state, so replaying the list always gives the same score (undo, the saved matches and the statistics all rely on
 that).
*>
module snooker::rules;

faultdef ILLEGAL_ACTION;

<* The balls in ascending value: the ordinal is the number of points. *>
enum Ball : char (String label)
{
	NONE   { "" },
	RED    { "Red" },
	YELLOW { "Yellow" },
	GREEN  { "Green" },
	BROWN  { "Brown" },
	BLUE   { "Blue" },
	PINK   { "Pink" },
	BLACK  { "Black" },
}

fn int Ball.value(self) @inline => self.ordinal;
fn Ball ball_of(int value) @inline => Ball::from_ordinal((char)value);

const int COLOURS_TOTAL = 27;     // yellow to black
const int MAX_PENALTY = 7;
const int MIN_PENALTY = 4;
const int SIX_REDS = 6;           // with six reds the rulebook has a few rules of its own (3.19)
const int SIX_REDS_MISSES = 5;    // in a row, at the most
const int MAX_BREAK_BALLS = 64;   // a break is 38 pots at the very most
const int MAX_HISTORY = 99;

enum Phase : char
{
	RACKED,      // the balls are set up, nobody has played yet
	PLAYING,
	DRAWING_LOTS, // black re-spotted at level scores: who plays first? (3.4(b))
	FRAME_OVER,
	MATCH_OVER,
}

<* What the striker has to play. *>
enum On : char
{
	RED,
	COLOUR,      // any colour, after a red
	SEQUENCE,    // the colours in ascending order
}

enum EndReason : char
{
	NONE,
	BLACK,       // the first pot or foul with only the black left (3.4(a))
	RESPOT,      // the same on a re-spotted black
	CONCEDED,
	CLAIMED,     // striker more than seven ahead with only the black left (2.1(b))
	UNREACHABLE, // striker more than seven behind with only the black left (2.1(c))
	MISSES,      // awarded after the third miss (3.14(d))
}

<* What the next player chooses after a foul. *>
enum AfterFoul : char (String key) // the key is the word in the files of store.c3
{
	OPPONENT   { "opponent plays" },      // from where the balls lie
	FREE_BALL  { "free ball" },           // the same, snookered (3.12)
	PLAY_AGAIN { "plays again" },         // the offender, from where the balls lie (3.10(h))
	REPLACED   { "miss and replaced" },   // a miss: the balls go back and the offender plays the stroke again (3.14(b))
	RESTORED   { "replaced" },            // the same, but no miss: a ball was touched before the stroke (3.10(i), 3.14(e))
	AWARD      { "miss and frame lost" }, // third miss after a warning (3.14(d)(ii))
	ANYWHERE   { "miss and cue ball anywhere" }, // fifth miss with six reds: the opponent places the white (3.19(b)(iii))
}

enum ActionKind : char
{
	START,       // the break-off
	POT,         // ball
	EXTRA_RED,   // one more red in the stroke that was just scored (3.3(g))
	MISSED,      // tried to pot a ball, without success
	SAFETY,      // did not try to
	FOUL,        // points, reds, after
	PENALTY,     // points; an infringement by the player who is not at the table (3.3(k))
	CONCEDE,     // player
	CLAIM,
	RERACK,      // stalemate (3.17)
	DRAW,        // player who starts on the re-spotted black
	NEXT,        // the balls are set up for the next frame
}

struct Action
{
	ActionKind kind;
	Ball ball;
	char points;
	char reds;       // reds pocketed (or knocked off the table) by a foul stroke; they stay down
	AfterFoul after;
	char player;
}

struct Config
{
	int reds;     // 15, 10 or 6
	int best_of;  // frames, odd; 0: play on without end
	int first;    // who breaks off in the first frame
}

struct Pot
{
	Ball ball;
	char points;  // differs from the ball's own value for a free ball
}

struct FrameResult
{
	int[2] score;
	int winner;
}

struct State
{
	Config config;
	Phase phase;
	On on;
	Ball next;          // SEQUENCE: the lowest colour still on the table
	int reds;           // left on the table
	int striker;
	int breaker;        // who broke off in this frame
	int frame;          // from 1
	int[2] score;
	int[2] frames;      // frames won
	int[2] best_break;  // highest in the match
	int break_points;
	Pot[MAX_BREAK_BALLS] pots; // the current break
	int pot_count;
	bool same_stroke;   // the last stroke potted a red: more reds may belong to it
	bool free_ball;
	int misses;         // misses in a row played again from the original position
	bool respotted;
	int respot_first;   // who started on the re-spotted black
	int winner;         // of the frame, or of the match when that is over
	EndReason reason;
	FrameResult[MAX_HISTORY] history; // the latest frames, the last one at the end
	int history_count;
}

fn void State.init(&self, Config config)
{
	*self = { .config = config, .frame = 1, .breaker = config.first };
	self.rack();
}

<* Sets up the balls for the current frame. *>
fn void State.rack(&self)
{
	self.phase = RACKED;
	self.score = {};
	self.reds = self.config.reds;
	self.on = RED;
	self.next = YELLOW;
	self.striker = self.breaker;
	self.respotted = false;
	self.winner = 0;
	self.reason = NONE;
	self.clear_turn();
}

<* Forgets everything that belongs to one turn at the table. *>
fn void State.clear_turn(&self)
{
	self.break_points = 0;
	self.pot_count = 0;
	self.same_stroke = false;
	self.free_ball = false;
	self.misses = 0;
}

fn int State.opponent(&self) @inline => 1 - self.striker;

<* Only the black is left: the next pot or foul decides the frame. *>
fn bool State.only_black(&self) => self.on == SEQUENCE && self.next == BLACK;

<* May this ball be potted now (as the ball on, or as a free ball)? *>
fn bool State.can_pot(&self, Ball ball)
{
	if (self.phase != PLAYING || ball == NONE) return false;
	switch (self.on)
	{
		case RED:
			return ball == RED || self.free_ball;
		case COLOUR:
			return ball != RED;
		case SEQUENCE:
			return ball == self.next || (self.free_ball && ball.value() > self.next.value());
	}
}

fn bool State.can_add_red(&self) => self.phase == PLAYING && self.same_stroke && self.reds > 0;

<* The points a pot of this ball scores: a free ball counts as the ball on (3.12(a)). *>
fn int State.pot_value(&self, Ball ball)
{
	switch (self.on)
	{
		case RED: return 1;
		case COLOUR: return ball.value();
		case SEQUENCE: return self.next.value();
	}
}

<* The least a foul costs: four, or the value of the ball on if that is more (3.11). *>
fn int State.min_penalty(&self)
{
	return self.on == SEQUENCE ? max(MIN_PENALTY, self.next.value()) : MIN_PENALTY;
}

<* The most that is left for the player at the table in this turn. *>
fn int State.remaining(&self)
{
	if (self.phase != PLAYING && self.phase != RACKED && self.phase != DRAWING_LOTS) return 0;
	int points = self.remaining_next_turn();
	if (self.on == COLOUR) points += Ball.BLACK.value();
	if (self.free_ball) points += self.on == RED ? Ball.RED.value() + Ball.BLACK.value() : self.next.value();
	return points;
}

<* The most a player who comes to the table afresh can score. *>
fn int State.remaining_next_turn(&self)
{
	if (self.on != SEQUENCE) return self.reds * (Ball.RED.value() + Ball.BLACK.value()) + COLOURS_TOTAL;
	int points = 0;
	for (int v = self.next.value(); v <= Ball.BLACK.value(); v++) points += v;
	return points;
}

<* How many points a player is behind beyond what the balls can still give them (0: can still draw level). *>
fn int State.points_short(&self, int player)
{
	if (self.phase != PLAYING) return 0;
	int available = player == self.striker ? self.remaining() : self.remaining_next_turn();
	return max(0, self.score[1 - player] - self.score[player] - available);
}

<* The fouls by the opponent this player needs at the least, each costing the minimum, to draw level. *>
fn int State.snookers_needed(&self, int player)
{
	int penalty = self.min_penalty();
	return (self.points_short(player) + penalty - 1) / penalty;
}

<* The striker may claim the frame (2.1(b)). *>
fn bool State.can_claim(&self)
{
	return self.phase == PLAYING && self.only_black()
		&& self.score[self.striker] - self.score[self.opponent()] > Ball.BLACK.value();
}

<* A further failure to hit the ball on may now cost the frame (3.14(d)(ii)). *>
fn bool State.miss_warning(&self) => self.misses >= 2;

<* A frame may only be conceded once a player needs penalty points (Section 4, Rule 2(b)). *>
fn bool State.can_concede(&self) => self.points_short(0) > 0 || self.points_short(1) > 0;

<* With six reds, the balls are not put back after a fifth miss in a row (3.19). *>
fn bool State.can_replace_miss(&self) => self.config.reds != SIX_REDS || self.misses + 1 < SIX_REDS_MISSES;

<* Whether a player needs penalty points before this foul or because of it. *>
fn bool State.penalty_points_needed(&self, int foul_points)
{
	if (self.can_concede()) return true;
	State after = *self;
	after.score[after.opponent()] += foul_points;
	return after.can_concede();
}

<* Once a player needs penalty points, only an intentional miss is a miss (3.14(a)(i)); not so in a sequence of them (3.14(d)(i)). *>
fn bool State.only_intentional_miss(&self, int foul_points) => self.misses == 0 && self.penalty_points_needed(foul_points);

<* Applies one action, or returns ILLEGAL_ACTION and leaves the state as it was. *>
fn void? State.apply(&self, Action a)
{
	switch (a.kind)
	{
		case START:
			if (self.phase != RACKED) return ILLEGAL_ACTION~;
			self.phase = PLAYING;
		case POT:
			if (!self.can_pot(a.ball)) return ILLEGAL_ACTION~;
			self.pot(a.ball);
		case EXTRA_RED:
			if (!self.can_add_red()) return ILLEGAL_ACTION~;
			self.reds--;
			self.add_to_break(RED, 1);
		case MISSED:
		case SAFETY:
			if (self.phase != PLAYING) return ILLEGAL_ACTION~;
			self.new_turn(self.opponent());
			self.check_unreachable();
		case FOUL:
			self.foul(a)!;
		case PENALTY:
			if (self.phase != PLAYING) return ILLEGAL_ACTION~;
			if (a.points < self.min_penalty() || a.points > MAX_PENALTY) return ILLEGAL_ACTION~;
			self.score[self.striker] += a.points;
			self.same_stroke = false;
			// The turn goes on, but on a re-spotted black any infringement ends the frame (3.4(b)(iv)).
			if (self.respotted) self.finish_on_black();
		case CONCEDE:
			if (!self.can_concede() || a.player > 1) return ILLEGAL_ACTION~;
			self.end_frame(1 - a.player, CONCEDED);
		case CLAIM:
			if (!self.can_claim()) return ILLEGAL_ACTION~;
			self.end_frame(self.striker, CLAIMED);
		case RERACK:
			if (self.phase != PLAYING) return ILLEGAL_ACTION~;
			if (self.respotted)
			{
				// Only the black is spotted again, and the same player starts (3.17(d)).
				self.new_turn(self.respot_first);
			}
			else
			{
				self.rack();
			}
		case DRAW:
			if (self.phase != DRAWING_LOTS || a.player > 1) return ILLEGAL_ACTION~;
			self.phase = PLAYING;
			self.respot_first = a.player;
			self.new_turn(a.player);
		case NEXT:
			if (self.phase != FRAME_OVER) return ILLEGAL_ACTION~;
			self.frame++;
			self.breaker = 1 - self.breaker; // 3.3(b)
			self.rack();
	}
}

<* Starts a turn. Its first ball on is a red, or the next colour once the reds are gone (3.3(g)). *>
fn void State.new_turn(&self, int player)
{
	self.clear_turn();
	self.striker = player;
	if (self.on == COLOUR) self.on = RED;
	if (self.on == RED && self.reds == 0) self.on = SEQUENCE;
}

fn void State.add_to_break(&self, Ball ball, int points)
{
	self.score[self.striker] += points;
	self.break_points += points;
	self.best_break[self.striker] = max(self.best_break[self.striker], self.break_points);
	if (self.pot_count < MAX_BREAK_BALLS) self.pots[self.pot_count++] = { ball, (char)points };
}

fn void State.pot(&self, Ball ball)
{
	self.add_to_break(ball, self.pot_value(ball));
	self.misses = 0;
	self.same_stroke = false;
	bool was_free = self.free_ball;
	self.free_ball = false;
	switch (self.on)
	{
		case RED:
			// A free ball is spotted again, so no red leaves the table for it.
			if (ball == RED) self.reds--;
			self.on = COLOUR;
			self.same_stroke = true;
		case COLOUR:
			self.on = self.reds > 0 ? On.RED : On.SEQUENCE;
		case SEQUENCE:
			if (was_free && ball != self.next) return; // spotted again; the same colour stays on
			if (ball == BLACK)
			{
				self.finish_on_black();
				return;
			}
			self.next = ball_of(ball.value() + 1);
			self.check_unreachable();
	}
}

fn void? State.foul(&self, Action a)
{
	if (self.phase != PLAYING) return ILLEGAL_ACTION~;
	if (a.points < self.min_penalty() || a.points > MAX_PENALTY || a.reds > self.reds) return ILLEGAL_ACTION~;
	if (a.after == AWARD && !self.miss_warning()) return ILLEGAL_ACTION~;
	if (a.after == REPLACED && !self.can_replace_miss()) return ILLEGAL_ACTION~;
	if (a.after == ANYWHERE && (self.can_replace_miss() || self.penalty_points_needed(a.points))) return ILLEGAL_ACTION~;
	int offender = self.striker;
	int other = self.opponent();
	self.score[other] += a.points;
	if (self.only_black())
	{
		self.finish_on_black();
		return;
	}
	if (a.after == REPLACED || a.after == RESTORED)
	{
		// Everything is as before the stroke, also a colour as the ball on and any reds that went down; only a free
		// ball is void now (3.12(f)). A warning stays in force either way (3.14(e)).
		int misses = a.after == REPLACED ? self.misses + 1 : self.misses;
		self.clear_turn();
		self.misses = misses;
		return;
	}
	self.reds -= a.reds;
	switch (a.after)
	{
		case AWARD:
			self.end_frame(other, MISSES);
		case PLAY_AGAIN:
			self.new_turn(offender);
		default:
			self.new_turn(other);
			self.free_ball = a.after == FREE_BALL;
	}
}

<* The black was potted or fouled on with nothing else left (3.4). *>
fn void State.finish_on_black(&self)
{
	if (self.score[0] == self.score[1])
	{
		self.clear_turn();
		self.phase = DRAWING_LOTS;
		self.respotted = true;
		return;
	}
	self.end_frame(self.score[0] > self.score[1] ? 0 : 1, self.respotted ? EndReason.RESPOT : EndReason.BLACK);
}

<* With only the black left, a striker more than seven behind has lost the frame (2.1(c)). *>
fn void State.check_unreachable(&self)
{
	if (!self.only_black() || self.respotted) return;
	if (self.score[self.opponent()] - self.score[self.striker] > Ball.BLACK.value())
	{
		self.end_frame(self.opponent(), UNREACHABLE);
	}
}

fn void State.end_frame(&self, int winner, EndReason reason)
{
	self.phase = FRAME_OVER;
	self.winner = winner;
	self.reason = reason;
	self.free_ball = false;
	self.same_stroke = false;
	self.frames[winner]++;
	if (self.history_count == MAX_HISTORY)
	{
		for (int i = 1; i < MAX_HISTORY; i++) self.history[i - 1] = self.history[i];
		self.history_count--;
	}
	self.history[self.history_count++] = { self.score, winner };
	if (self.config.best_of > 0 && self.frames[winner] > self.config.best_of / 2) self.phase = MATCH_OVER;
}
