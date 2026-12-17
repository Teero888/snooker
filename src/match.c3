<*
 A match: the settings, who plays, and the list of everything that happened. The score is always worked out from that
 list, so undo is "forget the last entry" and reaches back to the start of the match. How it is kept on disk is in
 store.c3.
*>
module snooker::match;
import snooker::rules, std::collections::list, libc;

const int GUEST = -1;       // somebody without a profile
const long PAUSE = 30 * 60; // seconds; a longer time without an entry was not spent playing

struct Entry
{
	Action action;
	long time;        // when it was entered, seconds since 1970; 0: not known
}

struct Match
{
	Config config;
	int[2] players;      // profiles (see store.c3) or GUEST, from left to right on the board
	long started;
	List{Entry} log;
	List{Entry} undone;  // for redo, the latest last
	State now;
	bool running;        // there is a match
	String file;         // owned; its name on disk, empty as long as it has none
}

fn long now() => (long)libc::time(null);

fn void Match.init(&self)
{
	*self = {};
	self.log.init(mem);
	self.undone.init(mem);
}

fn void Match.free(&self)
{
	self.log.free();
	self.undone.free();
	free(self.file);
	*self = {};
}

<* The name of its file; empty: it has none. *>
fn void Match.set_file(&self, String name)
{
	String copy;
	if (name.len) copy = name.copy(mem);
	free(self.file);
	self.file = copy;
}

<* Starts a new match; the old one is forgotten. *>
fn void Match.start(&self, Config config, int[2] players, long time = 0)
{
	self.players = players;
	self.config = config;
	self.started = time;
	self.log.clear();
	self.undone.clear();
	self.now.init(config);
	self.set_file("");
	self.running = true;
}

fn void? Match.play(&self, Action a, long time = 0)
{
	self.now.apply(a)!;
	self.log.push({ a, time });
	self.undone.clear();
}

fn bool Match.can_undo(&self) => self.log.len() > 0;
fn bool Match.can_redo(&self) => self.undone.len() > 0;

<* Takes back the last action and returns it. *>
fn Entry? Match.undo(&self)
{
	Entry e = self.log.pop()!;
	self.undone.push(e);
	self.replay();
	return e;
}

fn Entry? Match.redo(&self)
{
	Entry e = self.undone.pop()!;
	self.now.apply(e.action)!;
	self.log.push(e);
	return e;
}

<* The time between two entries, in seconds; nothing if it is so long that nobody was playing. *>
fn long playing_time(long from, long to)
{
	long gap = to - from;
	return from > 0 && gap > 0 && gap <= PAUSE ? gap : 0;
}

<*
 How long some entries in a row took, without the pauses; from is the time before the first one, 0 if that is where it
 begins. A further red and a new frame have no time of their own in the file, so they are passed over.
*>
fn long duration_of(Entry[] entries, long from = 0)
{
	long sum;
	foreach (e : entries)
	{
		if (e.action.kind == EXTRA_RED || e.action.kind == NEXT) continue;
		sum += playing_time(from, e.time);
		from = e.time;
	}
	return sum;
}

fn long Match.seconds(&self) => duration_of(self.log.array_view(), self.started);

<* The same from the latest break-off. *>
fn long Match.frame_seconds(&self)
{
	for (sz i = self.log.len() - 1; i >= 0; i--)
	{
		if (self.log[i].action.kind == START) return duration_of(self.log.array_view()[i..]);
	}
	return 0;
}

<* Works the state out again from the log. *>
fn void Match.replay(&self)
{
	self.now.init(self.config);
	for (sz i = 0; i < self.log.len(); i++)
	{
		if (catch self.now.apply(self.log[i].action))
		{
			while (self.log.len() > i) self.log.pop()!!;
			return;
		}
	}
}
