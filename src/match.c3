<*
 A match as it is kept and saved: the settings, the names and the list of everything that happened. The score is
 always worked out from that list, so undo is "forget the last entry" and reaches back to the start of the match, also
 after the program (or the power) was off.

 The file is plain text, one entry per line; see Match.to_text().
*>
module snooker::match;
import snooker::rules, std::collections::list, std::io, std::os::env, libc;

faultdef BAD_FILE, NO_HOME;

const int MAX_NAME = 16;          // characters
const int MAX_KNOWN_NAMES = 12;
const String HEADER = "snooker-match 1";

struct Match
{
	Config config;
	String[2] names;     // owned
	List{Action} log;
	List{Action} undone; // for redo, the latest last
	State now;
	bool running;        // a match has been started (or loaded)
}

fn void Match.init(&self)
{
	*self = {};
	self.log.init(mem);
	self.undone.init(mem);
}

fn void Match.free(&self)
{
	free(self.names[0]);
	free(self.names[1]);
	self.log.free();
	self.undone.free();
	*self = {};
}

<* Starts a new match; the old one is forgotten. *>
fn void Match.start(&self, Config config, String name0, String name1)
{
	String[2] names = { name0.copy(mem), name1.copy(mem) };
	free(self.names[0]);
	free(self.names[1]);
	self.names = names;
	self.config = config;
	self.log.clear();
	self.undone.clear();
	self.now.init(config);
	self.running = true;
}

fn void? Match.play(&self, Action a)
{
	self.now.apply(a)!;
	self.log.push(a);
	self.undone.clear();
}

fn bool Match.can_undo(&self) => self.log.len() > 0;
fn bool Match.can_redo(&self) => self.undone.len() > 0;

<* Takes back the last action and returns it. *>
fn Action? Match.undo(&self)
{
	Action a = self.log.pop()!;
	self.undone.push(a);
	self.replay();
	return a;
}

fn Action? Match.redo(&self)
{
	Action a = self.undone.pop()!;
	self.now.apply(a)!;
	self.log.push(a);
	return a;
}

<* Works the state out again from the log. Entries from the first impossible one on are dropped. *>
fn void Match.replay(&self)
{
	self.now.init(self.config);
	for (sz i = 0; i < self.log.len(); i++)
	{
		if (catch self.now.apply(self.log[i]))
		{
			while (self.log.len() > i) self.log.pop()!!;
			return;
		}
	}
}

// ---------------------------------------------------------------------------------------------
// The file

<* The whole match as text, in temp memory. *>
fn String Match.to_text(&self)
{
	DString out;
	out.tinit();
	out.appendf("%s\n", HEADER);
	out.appendf("name1 %s\nname2 %s\n", self.names[0], self.names[1]);
	out.appendf("reds %d\nbest_of %d\nfirst %d\nlog\n", self.config.reds, self.config.best_of, self.config.first);
	foreach (a : self.log)
	{
		out.append(a.kind.key);
		switch (a.kind)
		{
			case POT: out.appendf(" %d", a.ball.value());
			case FOUL: out.appendf(" %d %d %s", (int)a.points, (int)a.reds, a.after.key);
			case PENALTY: out.appendf(" %d", (int)a.points);
			case CONCEDE:
			case DRAW: out.appendf(" %d", (int)a.player);
			default: break;
		}
		out.append("\n");
	}
	return out.str_view();
}

fn Action? parse_action(String line)
{
	String[] w = line.tsplit(" ", skip_empty: true);
	if (w.len == 0) return BAD_FILE~;
	foreach (kind : ActionKind::values)
	{
		if (kind.key != w[0]) continue;
		Action a = { .kind = kind };
		sz want = 1;
		switch (kind)
		{
			case POT:
			case PENALTY:
			case CONCEDE:
			case DRAW: want = 2;
			case FOUL: want = 4;
			default: break;
		}
		if (w.len != want) return BAD_FILE~;
		char n = want > 1 ? w[1].to_char()! : 0;
		switch (kind)
		{
			case POT:
				if (n < 1 || n > 7) return BAD_FILE~;
				a.ball = rules::ball_of(n);
			case PENALTY:
				a.points = n;
			case CONCEDE:
			case DRAW:
				a.player = n;
			case FOUL:
				a.points = n;
				a.reds = w[2].to_char()!;
				bool found = false;
				foreach (after : AfterFoul::values)
				{
					if (after.key != w[3]) continue;
					a.after = after;
					found = true;
				}
				if (!found) return BAD_FILE~;
			default: break;
		}
		return a;
	}
	return BAD_FILE~;
}

<* Reads a match from text. Entries from the first unreadable one on are dropped, so the rest is still there. *>
fn void? Match.parse(&self, String text) => @pool()
{
	String[] lines = text.tsplit("\n");
	if (lines.len == 0 || lines[0].trim() != HEADER) return BAD_FILE~;
	String[2] names = { "Player 1", "Player 2" };
	Config config = { .reds = 15, .best_of = 1 };
	sz i = 1;
	for (; i < lines.len; i++)
	{
		String line = lines[i].trim();
		if (line == "log") break;
		sz space = line.index_of_char(' ') ?? line.len;
		String key = line[:space];
		String value = line[space..].trim();
		switch (key)
		{
			case "name1": if (value.len) names[0] = value;
			case "name2": if (value.len) names[1] = value;
			case "reds": config.reds = value.to_int()!;
			case "best_of": config.best_of = value.to_int()!;
			case "first": config.first = value.to_int()!;
		}
	}
	if (i == lines.len) return BAD_FILE~;
	if (config.reds < 1 || config.reds > 15 || config.best_of < 0 || config.first < 0 || config.first > 1) return BAD_FILE~;
	self.start(config, names[0], names[1]);
	for (i++; i < lines.len; i++)
	{
		Action? a = parse_action(lines[i].trim());
		if (catch a) break;
		self.log.push(a);
	}
	self.replay();
}

<* $XDG_DATA_HOME/snooker, by default ~/.local/share/snooker; created if missing. In temp memory. *>
fn String? data_dir()
{
	String base = env::tget_var("XDG_DATA_HOME") ?? "";
	if (base.len == 0 || base[0] != '/')
	{
		String home = env::tget_var("HOME") ?? "";
		if (home.len == 0) return NO_HOME~;
		base = string::tformat("%s/.local/share", home);
	}
	String dir = string::tformat("%s/snooker", base);
	if (!file::is_dir(dir)) path::mkdir(dir, true)!;
	return dir;
}

<* Writes a file so that a crash or a power cut leaves either the old or the new contents, never half of them. *>
fn void? write_safely(String name, String data) => @pool()
{
	String dir = data_dir()!;
	String path = string::tformat("%s/%s", dir, name);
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

fn void? Match.save(&self) => @pool()
{
	write_safely("match.txt", self.to_text())!;
}

fn void? Match.load(&self) => @pool()
{
	String path = string::tformat("%s/match.txt", data_dir()!);
	self.parse((String)file::load_temp(path)!)!;
}

// ---------------------------------------------------------------------------------------------
// Names that were used before, the latest first

fn void load_names(List{String}* names) => @pool()
{
	String? dir = data_dir();
	if (catch dir) return;
	char[]? data = file::load_temp(string::tformat("%s/names.txt", dir));
	if (catch data) return;
	foreach (line : ((String)data).tsplit("\n", skip_empty: true))
	{
		String name = line.trim();
		if (name.len && names.len() < MAX_KNOWN_NAMES) names.push(name.copy(mem));
	}
}

<* Puts a name at the front of the list. *>
fn void remember_name(List{String}* names, String name)
{
	String copy = name.copy(mem);
	for (sz i = names.len() - 1; i >= 0; i--)
	{
		if (names.get(i) != copy) continue;
		free(names.get(i));
		names.remove_at(i);
	}
	names.push_front(copy);
	while (names.len() > MAX_KNOWN_NAMES) free(names.pop()!!);
}

fn void? save_names(List{String}* names) => @pool()
{
	DString out;
	out.tinit();
	foreach (name : *names) out.appendf("%s\n", name);
	write_safely("names.txt", out.str_view())!;
}

// ---------------------------------------------------------------------------------------------
// Settings: one "key value" per line

<* The value of a setting; BAD_FILE if it was never set. In temp memory. *>
fn String? load_setting(String key)
{
	String data = (String)file::load_temp(string::tformat("%s/settings.txt", data_dir()!))!;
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
	if (try old = file::load_temp(string::tformat("%s/settings.txt", data_dir()!)))
	{
		foreach (line : ((String)old).tsplit("\n", skip_empty: true))
		{
			if (line[:(line.index_of_char(' ') ?? line.len)] != key) out.appendf("%s\n", line);
		}
	}
	out.appendf("%s %s\n", key, value);
	write_safely("settings.txt", out.str_view())!;
}
