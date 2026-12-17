<*
 Everything that is kept, in ~/.config/snooker ($XDG_CONFIG_HOME/snooker), as files that can be read and changed by hand:

   players.csv     a row per player: name, when the profile was made, "yes" if it was deleted, former names
   matches/*.csv   a file per match, finished or not
   settings.txt    one "key value" per line

 A match file has three blocks with an empty line between them: a summary, a row per frame and a row per turn. Only the
 settings of the match and the turns are read again. The rest (results, scores, durations) follows from them and is
 there for people; match_text() works it out again whenever the file is written. Durations leave out pauses of more than
 half an hour (match::PAUSE); the seconds per stroke do not.

 In the balls of a turn "red+red" are two reds in one stroke, "free-green" is the green as a free ball, and "penalty-4"
 are points for a foul of the player who was not at the table.

 A file is written as a whole after every click, so that a power cut leaves either the state before or the one after it.
*>
module snooker::store;
import snooker::rules, snooker::match, std::collections::list, std::io, std::os::env, libc;

faultdef NO_HOME, BAD_FILE, NAME_TAKEN;

const int MAX_NAME = 16; // characters
const String PLAYERS = "players.csv";
const String MATCHES = "matches";
// Who has no profile is written as one of these, after the side of the board.
const String[2] GUEST_NAMES = { "Player 1", "Player 2" };

struct Profile
{
	String name;         // owned
	long created;
	bool deleted;        // not shown any more; the matches stay
	List{String} former; // owned; the files of earlier matches still have these
}

<* An earlier match. *>
struct Record
{
	Config config;
	int[2] players;
	long started;
	Entry[] log;         // owned
}

struct Store
{
	List{Profile} profiles; // a player is known by the place in this list; it only grows
	List{Record} matches;   // all but the one that is played
}

fn void Store.init(&self)
{
	*self = {};
	self.profiles.init(mem);
	self.matches.init(mem);
}

fn void Store.free(&self)
{
	foreach (p : self.profiles)
	{
		free(p.name);
		foreach (f : p.former) free(f);
		p.former.free();
	}
	foreach (m : self.matches) free(m.log);
	self.profiles.free();
	self.matches.free();
	*self = {};
}

// ---------------------------------------------------------------------------------------------
// Players

<* The name as it is in the files. *>
fn String Store.name(&self, int player, int side) => player == match::GUEST ? GUEST_NAMES[side] : self.profiles[player].name;

<* The player who is or was called this, upper and lower case being the same; GUEST if there is none. *>
fn int Store.find(&self, String name) => @pool()
{
	String lower = name.to_lower_tcopy();
	foreach (i, p : self.profiles)
	{
		if (p.name.to_lower_tcopy() == lower) return (int)i;
		foreach (f : p.former) if (f.to_lower_tcopy() == lower) return (int)i;
	}
	return match::GUEST;
}

fn bool is_guest_name(String name) => name == GUEST_NAMES[0] || name == GUEST_NAMES[1];

<*
 Whether a name can be given to a new player, or to the player in except: not if somebody else has or had it, because
 the matches are found by it. A deleted player comes back with their name.
*>
fn bool Store.name_is_free(&self, String name, int except = match::GUEST)
{
	if (name.len == 0 || is_guest_name(name)) return false;
	int found = self.find(name);
	if (found == match::GUEST || found == except) return true;
	return except == match::GUEST && self.profiles[found].deleted;
}

<* A new player, or a deleted one with all their matches. The caller saves. *>
fn int? Store.add_player(&self, String name, long time)
{
	if (!self.name_is_free(name)) return NAME_TAKEN~;
	int player = self.find(name);
	if (player != match::GUEST)
	{
		self.profiles.get_ref(player).deleted = false;
		return player;
	}
	Profile p = { .name = name.copy(mem), .created = time };
	p.former.init(mem);
	self.profiles.push(p);
	return (int)self.profiles.len() - 1;
}

fn void? Store.rename_player(&self, int player, String name)
{
	if (!self.name_is_free(name, except: player)) return NAME_TAKEN~;
	Profile* p = self.profiles.get_ref(player);
	if (p.name == name) return;
	String copy = name.copy(mem);
	p.former.push(p.name);
	p.name = copy;
	// Back to a name from before
	for (sz i = p.former.len() - 1; i >= 0; i--)
	{
		if (p.former[i] != copy) continue;
		free(p.former[i]);
		p.former.remove_at(i);
	}
}

fn void Store.delete_player(&self, int player) => self.profiles.get_ref(player).deleted = true;

fn void? Store.save_players(&self) => @pool()
{
	DString out;
	out.tinit();
	put_row(&out, "name", "created", "deleted", "former names");
	foreach (p : self.profiles)
	{
		put_cells(&out, p.name, date_text(p.created), p.deleted ? "yes" : "");
		foreach (f : p.former) put_cells(&out, f);
		end_row(&out);
	}
	write_safely(PLAYERS, out.str_view())!;
}

fn void Store.read_players(&self, String text) => @pool()
{
	foreach (i, line : text.tsplit("\n", skip_empty: true))
	{
		String[] cells = cells_of(line);
		if (i == 0 || cells.len == 0 || !self.name_is_free(cells[0])) continue;
		int player = self.add_player(cells[0], cells.len > 1 ? time_of(cells[1], "") : 0)!!;
		Profile* p = self.profiles.get_ref(player);
		p.deleted = cells.len > 2 && cells[2].len > 0;
		for (sz n = 3; n < cells.len; n++) if (cells[n].len) p.former.push(cells[n].copy(mem));
	}
}

// ---------------------------------------------------------------------------------------------
// CSV

fn void put_cell(DString* out, String s) @private
{
	if (out.len() && out.char_at(out.len() - 1) != '\n') out.append_char(',');
	bool quote = s.contains(",") || s.contains("\"");
	if (quote) out.append_char('"');
	foreach (c : s)
	{
		if (c == '"') out.append_char('"');
		out.append_char(c);
	}
	if (quote) out.append_char('"');
}

fn void put_cells(DString* out, String... cells) @private
{
	foreach (c : cells) put_cell(out, c);
}

<* Ends a row, without the empty cells at its end. *>
fn void end_row(DString* out) @private
{
	while (out.len() > 1 && out.char_at(out.len() - 1) == ',') out.chop(out.len() - 1);
	out.append_char('\n');
}

fn void put_row(DString* out, String... cells) @private
{
	put_cells(out, ...cells);
	end_row(out);
}

<* Takes a row apart. In temp memory. *>
fn String[] cells_of(String line)
{
	List{String} cells;
	cells.tinit();
	DString cell;
	cell.tinit();
	bool quoted;
	line = line.trim("\r\n");
	for (sz i = 0; i <= line.len; i++)
	{
		if (i == line.len || (line[i] == ',' && !quoted))
		{
			cells.push(cell.copy_str(tmem).trim());
			cell.clear();
		}
		else if (line[i] != '"')
		{
			cell.append_char(line[i]);
		}
		else if (quoted && i + 1 < line.len && line[i + 1] == '"')
		{
			cell.append_char('"');
			i++;
		}
		else
		{
			quoted = !quoted;
		}
	}
	return cells.array_view();
}

fn String number(int n, bool show_zero = true) => n || show_zero ? string::tformat("%d", n) : "";

fn Tm local_time(long time) @private
{
	Tm tm;
	Time_t t = (Time_t)time;
	libc::localtime_r(&t, &tm);
	return tm;
}

fn String date_text(long time)
{
	if (time <= 0) return "";
	Tm tm = local_time(time);
	return string::tformat("%04d-%02d-%02d", tm.tm_year + 1900, tm.tm_mon + 1, tm.tm_mday);
}

fn String clock_text(long time)
{
	if (time <= 0) return "";
	Tm tm = local_time(time);
	return string::tformat("%02d:%02d:%02d", tm.tm_hour, tm.tm_min, tm.tm_sec);
}

fn String duration_text(long seconds)
{
	seconds = max(seconds, 0L);
	return string::tformat("%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60);
}

<* The seconds since 1970 of a date such as 2026-12-17 and a time such as 19:04:31; 0 if that is none. *>
fn long time_of(String date, String clock)
{
	if (date.len != 10) return 0;
	Tm tm = {
		.tm_year = (CInt)(date[0:4].to_int() ?? 0) - 1900,
		.tm_mon = (CInt)(date[5:2].to_int() ?? 0) - 1,
		.tm_mday = (CInt)(date[8:2].to_int() ?? 0),
		.tm_hour = clock.len >= 5 ? (CInt)(clock[0:2].to_int() ?? 0) : 0,
		.tm_min = clock.len >= 5 ? (CInt)(clock[3:2].to_int() ?? 0) : 0,
		.tm_sec = clock.len >= 8 ? (CInt)(clock[6:2].to_int() ?? 0) : 0,
		.tm_isdst = -1,
	};
	if (tm.tm_year < 100 || tm.tm_mon < 0 || tm.tm_mday < 1) return 0;
	return max(c_mktime(&tm), 0L);
}

extern fn long c_mktime(Tm* tm) @cname("mktime") @private; // the library's own declaration has the wrong type

// ---------------------------------------------------------------------------------------------
// Writing a match

const String POTTED_FREE = "free-";
const String PENALTY_MARK = "penalty-";
const String END_MISSED = "missed";
const String END_SAFETY = "safety";
const String END_FOUL = "foul";
const String END_CLAIM = "claimed the frame";
const String END_CONCEDED = " conceded"; // after the name
const String END_RESTART = "stalemate";
const String END_FRAME = "frame over";
const String END_LEVEL = "level";

<* A turn at the table while it is put together. *>
struct Turn @private
{
	int number;       // in the frame
	long start;
	long duration;    // seconds
	long last;        // time of the latest stroke
	DString balls;
	DString seconds;  // per stroke
}

fn void Turn.begin(&self, long time)
{
	self.number++;
	self.start = self.last = time;
	self.duration = 0;
	self.balls.clear();
	self.seconds.clear();
}

fn void Turn.stroke(&self, long time)
{
	if (self.seconds.len()) self.seconds.append_char(' ');
	self.seconds.appendf("%d", max(time - self.last, 0L));
	self.duration += match::playing_time(self.last, time);
	self.last = time;
}

fn void Turn.potted(&self, String what)
{
	if (self.balls.len()) self.balls.append_char(' ');
	self.balls.append(what);
}

<* The whole file of a match, in temp memory. *>
fn String Store.match_text(&self, Match* m)
{
	String[2] names = { self.name(m.players[0], 0), self.name(m.players[1], 1) };
	DString frames, turns;
	frames.tinit();
	turns.tinit();
	put_row(&frames, "frame", "date", "time", "duration", "winner", names[0], names[1], "decided by");
	put_row(&turns, "frame", "turn", "date", "time", "duration", "player", "balls", "break", "seconds per stroke", "ended by",
		"penalty", "reds down", "then", names[0], names[1]);

	State s;
	s.init(m.config);
	Turn turn;
	turn.balls.tinit();
	turn.seconds.tinit();
	long frame_start;
	sz frame_first;   // the entry of the break-off
	foreach (i, e : m.log)
	{
		Action a = e.action;
		int striker = s.striker;
		int points = s.pot_value(a.ball);
		int made = s.break_points;
		if (catch s.apply(a)) break;
		String ended;
		switch (a.kind)
		{
			case START:
				frame_start = e.time;
				frame_first = i;
				turn.number = 0;
				turn.begin(e.time);
			case POT:
				turn.stroke(e.time);
				String ball = a.ball.label.to_lower_tcopy();
				turn.potted(points == a.ball.value() ? ball : POTTED_FREE.tconcat(ball));
				made += points;
			case EXTRA_RED:
				turn.balls.append("+red");
				made++;
			case PENALTY:
				turn.stroke(e.time);
				turn.potted(string::tformat("%s%d", PENALTY_MARK, (int)a.points));
			case MISSED: ended = END_MISSED;
			case SAFETY: ended = END_SAFETY;
			case FOUL: ended = END_FOUL;
			case CLAIM: ended = END_CLAIM;
			case CONCEDE: ended = names[a.player].tconcat(END_CONCEDED);
			case RERACK: ended = END_RESTART;
			case DRAW: turn.begin(e.time);
			case NEXT: break;
		}
		if (ended.len)
		{
			turn.stroke(e.time);
		}
		else if (s.phase != PLAYING && a.kind != NEXT)
		{
			ended = s.phase == DRAWING_LOTS ? END_LEVEL : END_FRAME;
		}
		bool frame_over = (s.phase == FRAME_OVER || s.phase == MATCH_OVER);
		bool last = i == m.log.len() - 1;
		if (ended.len || (last && s.phase == PLAYING))
		{
			bool foul = a.kind == FOUL;
			put_row(&turns, number(s.frame), number(turn.number), date_text(turn.start), clock_text(turn.start),
				duration_text(turn.duration), names[striker_of_row(a, striker, &s)], turn.balls.str_view(), number(made),
				turn.seconds.str_view(), ended, foul ? number(a.points) : "", foul ? number(a.reds, false) : "", foul ? a.after.key : "",
				number(s.score[0]), number(s.score[1]));
			if (s.phase == PLAYING) turn.begin(e.time);
		}
		if (frame_over || (last && (s.phase == PLAYING || s.phase == DRAWING_LOTS)))
		{
			put_row(&frames, number(s.frame), date_text(frame_start), clock_text(frame_start), duration_text(match::duration_of(m.log.array_view()[frame_first..i])),
				frame_over ? names[s.winner] : "", number(s.score[0]), number(s.score[1]), frame_over ? reason_text(s.reason) : "");
		}
	}

	DString out;
	out.tinit();
	put_row(&out, "date", date_text(m.started));
	put_row(&out, "time", clock_text(m.started));
	put_row(&out, "duration", duration_text(m.seconds()));
	put_row(&out, "player 1", names[0]);
	put_row(&out, "player 2", names[1]);
	put_row(&out, "reds", number(m.config.reds));
	put_row(&out, "best of", m.config.best_of ? number(m.config.best_of) : "open end");
	put_row(&out, "frames won", number(s.frames[0]), number(s.frames[1]));
	put_row(&out, "highest break", number(s.best_break[0]), number(s.best_break[1]));
	put_row(&out, "winner", s.phase == MATCH_OVER ? names[s.winner] : "not finished");
	out.append("\n");
	out.append(frames.str_view());
	out.append("\n");
	out.append(turns.str_view());
	return out.str_view();
}

<* Whose turn a row is about: after a break-off or a draw it has only just begun. *>
fn int striker_of_row(Action a, int before, State* after) => a.kind == START || a.kind == DRAW ? after.striker : before;

fn String reason_text(EndReason r) @private
{
	switch (r)
	{
		case NONE: return "";
		case BLACK: return "black";
		case RESPOT: return "re-spotted black";
		case CONCEDED: return "concession";
		case CLAIMED: return "claim";
		case UNREACHABLE: return "more than seven behind on the black";
		case MISSES: return "third miss";
	}
}

<* Gives the match a file name as soon as there is something to keep, and writes it; without any entry there is no file. *>
fn void? Store.save_match(&self, Match* m) => @pool()
{
	String dir = path_of(MATCHES)!;
	if (!file::is_dir(dir)) path::mkdir(dir, true)!;
	if (m.log.len() == 0)
	{
		if (m.file.len) file::delete(string::tformat("%s/%s", dir, m.file))!;
		m.set_file("");
		return;
	}
	if (m.file.len == 0)
	{
		String base = string::tformat("%s_%s_%s_%s", date_text(m.started), clock_text(m.started).treplace(":", "-"),
			file_part(self.name(m.players[0], 0)), file_part(self.name(m.players[1], 1)));
		String name = base.tconcat(".csv");
		for (int n = 2; file::exists(string::tformat("%s/%s", dir, name)); n++) name = string::tformat("%s_%d.csv", base, n);
		m.set_file(name);
	}
	write_safely(string::tformat("%s/%s", MATCHES, m.file), self.match_text(m))!;
}

<* A name with nothing in it that is trouble in a file name. *>
fn String file_part(String name) @private
{
	DString out;
	out.tinit();
	foreach (c : name) out.append_char(c < 0x80 && !c.is_alnum() && c != '-' ? '_' : c);
	return out.str_view();
}

// ---------------------------------------------------------------------------------------------
// Reading

<*
 Reads the players and all matches. The latest match becomes the one that can be played on; not if something in it could
 not be read, so that its file is never written over.
*>
fn void? Store.load(&self, Match* m) => @pool()
{
	String players = path_of(PLAYERS)!;
	if (file::is_file(players)) self.read_players((String)file::load_temp(players)!);
	String dir = path_of(MATCHES)!;
	if (!file::is_dir(dir)) return;
	List{Match} all;
	all.tinit();
	foreach (entry : path::ls(tmem, path::tnew(dir)!)!)
	{
		String name = (String)entry;
		if (!name.ends_with(".csv")) continue;
		char[]? text = file::load_temp(string::tformat("%s/%s", dir, name));
		if (catch text)
		{
			io::eprintfn("%s/%s cannot be read", dir, name);
			continue;
		}
		Match one;
		one.init();
		if (catch self.read_match(&one, (String)text))
		{
			io::eprintfn("%s/%s: not everything in it could be read", dir, name);
		}
		else
		{
			one.set_file(name);
		}
		if (!one.running)
		{
			one.free();
			continue;
		}
		all.push(one);
	}
	sz latest = -1;
	for (sz i = 0; i < all.len(); i++) if (latest < 0 || all.get_ref(i).started > all.get_ref(latest).started) latest = i;
	for (sz i = 0; i < all.len(); i++)
	{
		Match* one = all.get_ref(i);
		if (i == latest && one.file.len)
		{
			m.free();
			*m = *one;
			continue;
		}
		self.archive(one);
		one.free();
	}
}

<* Adds a match to the earlier ones. *>
fn void Store.archive(&self, Match* m)
{
	if (m.running && m.log.len()) self.matches.push({ m.config, m.players, m.started, m.log.to_array(mem) });
}

<* The player with a name. One without a profile gets it: the file may come from somewhere else. *>
fn int Store.player_named(&self, String name, long time)
{
	if (is_guest_name(name)) return match::GUEST;
	int player = self.find(name);
	return player == match::GUEST ? self.add_player(name, time) ?? match::GUEST : player;
}

fn int? side_named(String[2] names, String name) @private
{
	if (name == names[0]) return 0;
	if (name == names[1]) return 1;
	return BAD_FILE~;
}

<* Reads a match. BAD_FILE if there is something wrong; what is before that counts. *>
fn void? Store.read_match(&self, Match* m, String text) => @pool()
{
	Config config;
	String[2] names;
	String date, clock;
	bool turns;
	foreach (line : text.tsplit("\n"))
	{
		String[] c = cells_of(line);
		if (c.len < 2 || !c[0].len) continue; // a spreadsheet program fills empty rows up with commas
		if (turns)
		{
			if (!m.running)
			{
				if (config.reds < 1 || config.reds > 15 || config.best_of < 0 || !names[0].len || !names[1].len) return BAD_FILE~;
				if (c.len < 6) return BAD_FILE~;
				config.first = side_named(names, c[5])!;
				long started = time_of(date, clock);
				m.start(config, { self.player_named(names[0], started), self.player_named(names[1], started) }, started);
			}
			read_turn(m, names, c)!;
			continue;
		}
		switch (c[0])
		{
			case "date": date = c[1];
			case "time": clock = c[1];
			case "player 1": names[0] = c[1];
			case "player 2": names[1] = c[1];
			case "reds": config.reds = c[1].to_int()!;
			case "best of": config.best_of = c[1].to_int() ?? 0;
			case "frame": turns = c[1] == "turn";
		}
	}
}

<* Plays a turn from its row: frame, turn, date, time, duration, player, balls, break, seconds, ended, penalty, reds, then. *>
fn void? read_turn(Match* m, String[2] names, String[] given) @private
{
	String[13] c;
	for (sz i = 0; i < min(given.len, 13); i++) c[i] = given[i];
	long time = time_of(c[2], c[3]);
	int side = side_named(names, c[5])!;
	if (m.now.phase == FRAME_OVER) m.play({ .kind = NEXT }, time)!;
	if (m.now.phase == RACKED) m.play({ .kind = START }, time)!;
	if (m.now.phase == DRAWING_LOTS) m.play({ .kind = DRAW, .player = (char)side }, time)!;
	if (m.now.striker != side) return BAD_FILE~;

	String[] seconds = c[8].tsplit(" ", skip_empty: true);
	sz stroke;
	foreach (what : c[6].tsplit(" ", skip_empty: true))
	{
		if (stroke < seconds.len && time > 0) time += seconds[stroke].to_int() ?? 0;
		stroke++;
		if (what.starts_with(PENALTY_MARK))
		{
			m.play({ .kind = PENALTY, .points = what[PENALTY_MARK.len..].to_char()! }, time)!;
			continue;
		}
		if (what.starts_with(POTTED_FREE)) what = what[POTTED_FREE.len..];
		foreach (i, ball : what.tsplit("+"))
		{
			m.play(i == 0 ? (Action){ .kind = POT, .ball = ball_named(ball)! } : (Action){ .kind = EXTRA_RED }, time)!;
		}
	}
	if (stroke < seconds.len && time > 0) time += seconds[stroke].to_int() ?? 0;
	String ended = c[9];
	switch (ended)
	{
		case "":
		case END_FRAME:
		case END_LEVEL: return;
		case END_MISSED: return m.play({ .kind = MISSED }, time);
		case END_SAFETY: return m.play({ .kind = SAFETY }, time);
		case END_CLAIM: return m.play({ .kind = CLAIM }, time);
		case END_RESTART: return m.play({ .kind = RERACK }, time);
		case END_FOUL:
			Action foul = { .kind = FOUL, .points = c[10].to_char()!, .reds = c[11].len ? c[11].to_char()! : 0, .after = after_named(c[12])! };
			return m.play(foul, time);
	}
	if (!ended.ends_with(END_CONCEDED)) return BAD_FILE~;
	m.play({ .kind = CONCEDE, .player = (char)side_named(names, ended[:ended.len - END_CONCEDED.len])! }, time)!;
}

fn Ball? ball_named(String name) @private
{
	for (int v = 1; v <= 7; v++) if (rules::ball_of(v).label.to_lower_tcopy() == name) return rules::ball_of(v);
	return BAD_FILE~;
}

fn AfterFoul? after_named(String name) @private
{
	foreach (a : AfterFoul::values) if (a.key == name) return a;
	return BAD_FILE~;
}

// ---------------------------------------------------------------------------------------------
// Files

<* $XDG_CONFIG_HOME/snooker, by default ~/.config/snooker; created if missing. In temp memory. *>
fn String? config_dir()
{
	String base = env::tget_var("XDG_CONFIG_HOME") ?? "";
	if (base.len == 0 || base[0] != '/')
	{
		String home = env::tget_var("HOME") ?? "";
		if (home.len == 0) return NO_HOME~;
		base = string::tformat("%s/.config", home);
	}
	String dir = string::tformat("%s/snooker", base);
	if (!file::is_dir(dir)) path::mkdir(dir, true)!;
	return dir;
}

fn String? path_of(String name) => string::tformat("%s/%s", config_dir()!, name);

<* Writes a file so that a crash or a power cut leaves either the old or the new contents, never half of them. *>
fn void? write_safely(String name, String data) => @pool()
{
	String path = path_of(name)!;
	String tmp = string::tformat("%s.tmp", path);
	File f = file::open(tmp, "wb")!;
	if (catch err = write_and_sync(&f, data))
	{
		(void)f.close();
		return err~;
	}
	f.close()!;
	if (libc::rename(tmp.zstr_tcopy(), path.zstr_tcopy()) != 0) return io::GENERAL_ERROR~;
}

extern fn CInt fsync(CInt fd) @private;

fn void? write_and_sync(File* f, String data) @private
{
	f.write(data)!;
	f.flush()!;
	fsync((CInt)f.fd());
}

<* The value of a setting; BAD_FILE if it was never set. In temp memory. *>
fn String? load_setting(String key)
{
	String data = (String)file::load_temp(path_of("settings.txt")!)!;
	foreach (line : data.tsplit("\n", skip_empty: true))
	{
		sz space = line.index_of_char(' ') ?? line.len;
		if (line[:space] == key) return line[space..].trim();
	}
	return BAD_FILE~;
}

fn void? save_setting(String key, String value) => @pool()
{
	DString out;
	out.tinit();
	if (try old = file::load_temp(path_of("settings.txt")!))
	{
		foreach (line : ((String)old).tsplit("\n", skip_empty: true))
		{
			if (line[:(line.index_of_char(' ') ?? line.len)] != key) out.appendf("%s\n", line);
		}
	}
	out.appendf("%s %s\n", key, value);
	write_safely("settings.txt", out.str_view())!;
}
