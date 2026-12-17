<* What can be said about a player, worked out from the events of all their matches. *>
module snooker::stats;
import snooker::rules, snooker::match, snooker::store, std::collections::list;

const int EVERYONE = -2;            // as the opponent; -1 is a guest
const long LONGEST_STROKE = 300;    // seconds; after that somebody was away from the table
const int[4] BREAKS = { 20, 30, 50, 100 };

struct Stats
{
	int matches, matches_won;       // those that were played to the end
	int frames, frames_won;
	int[8] pots;                    // by the value of the ball
	int points;                     // from pots
	int missed, safeties;
	int fouls, points_given;        // by the player, with the penalties
	int misses;                     // fouls that were called a miss
	int points_received;            // from fouls of the opponents
	int visits;                     // turns with at least one pot
	int best_break;
	int[4] breaks;                  // of at least BREAKS
	int strokes;                    // with a known time
	long stroke_time;               // seconds
	int timed_frames;
	long frame_time;
}

fn int Stats.potted(&self)
{
	int n;
	foreach (p : self.pots) n += p;
	return n;
}

<* a of b in percent, rounded; -1 if there is nothing to divide by. *>
fn int percent(int a, int b) => b > 0 ? (a * 200 + b) / (2 * b) : -1;

<* Pots out of all attempts. *>
fn int Stats.pot_success(&self) => percent(self.potted(), self.potted() + self.missed);

fn void Stats.add_break(&self, int points)
{
	self.visits++;
	self.best_break = max(self.best_break, points);
	foreach (i, least : BREAKS) if (points >= least) self.breaks[i]++;
}

fn void Stats.add(&self, Stats* o)
{
	self.matches += o.matches;
	self.matches_won += o.matches_won;
	self.frames += o.frames;
	self.frames_won += o.frames_won;
	for (int i = 0; i < 8; i++) self.pots[i] += o.pots[i];
	self.points += o.points;
	self.missed += o.missed;
	self.safeties += o.safeties;
	self.fouls += o.fouls;
	self.points_given += o.points_given;
	self.misses += o.misses;
	self.points_received += o.points_received;
	self.visits += o.visits;
	self.best_break = max(self.best_break, o.best_break);
	for (int i = 0; i < 4; i++) self.breaks[i] += o.breaks[i];
	self.strokes += o.strokes;
	self.stroke_time += o.stroke_time;
	self.timed_frames += o.timed_frames;
	self.frame_time += o.frame_time;
}

<* Everything a player did, against one opponent or against EVERYONE. *>
fn Stats of_player(Store* store, Match* current, int player, int opponent = EVERYONE)
{
	Stats total;
	foreach (r : store.matches) total.collect(r.config, r.players, r.log, player, opponent);
	if (current.running) total.collect(current.config, current.players, current.log.array_view(), player, opponent);
	return total;
}

fn void Stats.collect(&self, Config config, int[2] players, Entry[] log, int player, int opponent)
{
	int side = players[0] == player ? 0 : 1;
	if (players[side] != player || (opponent != EVERYONE && players[1 - side] != opponent)) return;
	self.collect_match(config, log, side);
}

<* Plays a match again and counts what the player on one side does. *>
fn void Stats.collect_match(&self, Config config, Entry[] log, int side)
{
	State s;
	s.init(config);
	Stats frame;     // the present frame: a stalemate makes it as if it had never been
	int run;         // the present break
	long last;       // time of the entry before
	sz first;        // the entry of the break-off
	foreach (i, e : log)
	{
		Action a = e.action;
		bool mine = s.striker == side;
		int value = a.kind == EXTRA_RED ? 1 : s.pot_value(a.ball);
		if (catch s.apply(a)) break;
		bool stroke = false;
		switch (a.kind)
		{
			case START:
				first = i;
			case POT:
			case EXTRA_RED:
				stroke = a.kind == POT;
				if (!mine) break;
				frame.pots[a.kind == POT ? a.ball.value() : 1]++;
				frame.points += value;
				run += value;
			case MISSED:
				stroke = true;
				if (mine) frame.missed++;
			case SAFETY:
				stroke = true;
				if (mine) frame.safeties++;
			case FOUL:
				stroke = true;
				bool miss = a.after == REPLACED || a.after == AWARD || a.after == ANYWHERE;
				frame.count_foul(mine, a.points);
				if (mine && miss) frame.misses++;
			case PENALTY:
				frame.count_foul(!mine, a.points);
			case RERACK:
				if (s.phase == RACKED) frame = {};
				run = 0;
			default: break;
		}
		long took = e.time - last;
		if (stroke && mine && last > 0 && took >= 0 && took <= LONGEST_STROKE)
		{
			frame.strokes++;
			frame.stroke_time += took;
		}
		if (e.time > 0) last = e.time;

		// The other player's penalty does not interrupt a break.
		bool turn_over = a.kind == MISSED || a.kind == SAFETY || a.kind == FOUL || s.phase != PLAYING;
		if (run > 0 && turn_over)
		{
			frame.add_break(run);
			run = 0;
		}
		if ((s.phase == FRAME_OVER || s.phase == MATCH_OVER) && a.kind != NEXT)
		{
			frame.frames = 1;
			frame.frames_won = s.winner == side ? 1 : 0;
			if (log[first].time > 0)
			{
				frame.timed_frames = 1;
				frame.frame_time = match::duration_of(log[first..i]);
			}
			self.add(&frame);
			frame = {};
		}
	}
	if (run > 0) frame.add_break(run);
	self.add(&frame);
	if (s.phase == MATCH_OVER)
	{
		self.matches++;
		if (s.winner == side) self.matches_won++;
	}
}

fn void Stats.count_foul(&self, bool mine, int points)
{
	if (mine)
	{
		self.fouls++;
		self.points_given += points;
	}
	else
	{
		self.points_received += points;
	}
}
