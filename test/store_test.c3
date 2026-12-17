module snooker::store_test;
import snooker::rules, snooker::match, snooker::store, snooker::stats, std::collections::list, std::os::env, std::io;

extern fn CInt getpid() @local;

const long T = 1_790_000_000;

<* A folder of its own for each test instead of the real one. *>
struct Sandbox
{
	String dir;
	String old;
	Store store;
	Match match;
}

fn void Sandbox.enter(&self, String name)
{
	self.old = (env::tget_var("XDG_CONFIG_HOME") ?? "").copy(mem);
	self.dir = string::format(mem, "%s/snooker-test-%d-%s", (String)path::temp_directory(tmem)!!, (int)getpid(), name);
	env::set_var("XDG_CONFIG_HOME", self.dir);
	self.open();
}

fn void Sandbox.open(&self)
{
	self.store.init();
	self.match.init();
	self.store.load(&self.match)!!;
}

<* As if the program was closed and started again. *>
fn void Sandbox.reopen(&self)
{
	self.store.free();
	self.match.free();
	self.open();
}

fn void Sandbox.leave(&self)
{
	self.store.free();
	self.match.free();
	(void)path::rmtree(path::tnew(self.dir)!!);
	if (self.old.len) { env::set_var("XDG_CONFIG_HOME", self.old); } else { env::clear_var("XDG_CONFIG_HOME"); }
	free(self.old);
	free(self.dir);
}

fn void Sandbox.play(&self, Action a, long time = T)
{
	self.match.play(a, time)!!;
	self.store.save_match(&self.match)!!;
}

fn String Sandbox.file(&self) => (String)file::load_temp(string::tformat("%s/snooker/matches/%s", self.dir, self.match.file))!!;

fn String at(long t) => string::tformat("%s,%s", store::date_text(T + t), store::clock_text(T + t));

<* The file of a short match, word for word. *>
fn void the_file() @test => @pool()
{
	Sandbox s;
	s.enter("file");
	defer s.leave();
	int ann = s.store.add_player("Ann", T)!!;
	int joerg = s.store.add_player(`Jörg "B", jr.`, T)!!;
	s.match.start({ .reds = 6, .best_of = 3, .first = 1 }, { ann, joerg }, T);
	s.store.save_match(&s.match)!!;
	assert(s.match.file.len == 0, "nothing to keep yet");
	s.play({ .kind = START }, T + 10);
	assert(s.match.file.ends_with("_Ann_Jörg__B___jr_.csv"), "%s", s.match.file);
	s.play({ .kind = POT, .ball = RED }, T + 30);
	s.play({ .kind = EXTRA_RED }, T + 32);
	s.play({ .kind = POT, .ball = PINK }, T + 45);
	s.play({ .kind = PENALTY, .points = 5 }, T + 50);
	s.play({ .kind = FOUL, .points = 6, .reds = 1, .after = FREE_BALL }, T + 70);
	s.play({ .kind = POT, .ball = GREEN }, T + 100);
	s.play({ .kind = MISSED }, T + 4000);
	s.play({ .kind = SAFETY }, T + 4010);
	String day = store::date_text(T);
	String want = string::tformat("date,%s\ntime,%s\nduration,0:01:50\nplayer 1,Ann\nplayer 2,\"Jörg \"\"B\"\", jr.\"\nreds,6\nbest of,3\n"
		"frames won,0,0\nhighest break,1,8\nwinner,not finished\n\n", day, store::clock_text(T));
	String text = s.file();
	assert(text.starts_with(want), "%s", text);
	String[] lines = text.tsplit("\n");
	assert(lines[11] == `frame,date,time,duration,winner,Ann,"Jörg ""B"", jr.",decided by`, "%s", lines[11]);
	assert(lines[12] == string::tformat("1,%s,0:01:40,,7,13", at(10)), "%s", lines[12]);
	assert(lines[14] == `frame,turn,date,time,duration,player,balls,break,seconds per stroke,ended by,penalty,reds down,then,Ann,"Jörg ""B"", jr."`);
	assert(lines[15] == string::tformat(`1,1,%s,0:01:00,"Jörg ""B"", jr.",red+red pink penalty-5,8,20 15 5 20,foul,6,1,free ball,6,13`, at(10)), "%s", lines[15]);
	assert(lines[16] == string::tformat("1,2,%s,0:00:30,Ann,free-green,1,30 3900,missed,,,,7,13", at(70)), "%s", lines[16]);
	assert(lines[17] == string::tformat(`1,3,%s,0:00:10,"Jörg ""B"", jr.",,0,10,safety,,,,7,13`, at(4000)), "%s", lines[17]);
	assert(lines.len == 19 && lines[18] == "", "nothing has happened in the next turn yet");
}

<* Every kind of entry is there again after a restart, and undo works on from there. *>
fn void everything_is_kept() @test => @pool()
{
	Sandbox s;
	s.enter("kept");
	defer s.leave();
	int ann = s.store.add_player("Ann", T)!!;
	s.store.save_players()!!;
	s.match.start({ .reds = 15, .best_of = 3, .first = 1 }, { ann, match::GUEST }, T);
	s.play({ .kind = START });
	s.play({ .kind = FOUL, .points = 4, .after = REPLACED });
	s.play({ .kind = FOUL, .points = 4, .after = RESTORED });
	s.play({ .kind = FOUL, .points = 4, .after = PLAY_AGAIN });
	s.play({ .kind = RERACK });
	s.play({ .kind = START });
	while (!s.match.now.can_concede()) s.play({ .kind = FOUL, .points = 7, .after = PLAY_AGAIN });
	s.play({ .kind = CONCEDE, .player = 1 });
	s.play({ .kind = NEXT });
	s.play({ .kind = START });
	s.play({ .kind = POT, .ball = RED });
	State before = s.match.now;
	String text = s.file();
	assert(text.contains("Player 2 conceded") && text.contains(",Ann,154,0,concession\n"), "%s", text);
	s.reopen();
	assert(s.store.profiles.len() == 1 && s.store.matches.len() == 0 && s.match.running);
	assert(s.match.now.score == before.score && s.match.now.frames == before.frames && s.match.now.frame == 2 && s.match.now.on == COLOUR);
	assert(s.match.players[0] == ann && s.match.players[1] == match::GUEST && s.match.config.first == 1 && s.match.started == T);
	assert(s.file() == s.store.match_text(&s.match));
	s.match.undo()!!;
	s.store.save_match(&s.match)!!;
	assert(s.file().len < text.len);
	s.match.redo()!!;
	s.store.save_match(&s.match)!!;
	assert(s.file() == text);
	// Taken back to the start there is nothing left to keep.
	String path = string::tformat("%s/snooker/matches/%s", s.dir, s.match.file);
	while (s.match.can_undo()) s.match.undo()!!;
	s.store.save_match(&s.match)!!;
	assert(!file::is_file(path) && s.match.file.len == 0);
	// The next match gets its own file, and the latest one is played on.
	for (int i = 1; i <= 2; i++)
	{
		s.store.archive(&s.match);
		s.match.start({ .reds = 6, .best_of = 1 }, { ann, match::GUEST }, T + i);
		s.play({ .kind = START });
		s.play({ .kind = POT, .ball = RED });
		s.play({ .kind = POT, .ball = rules::ball_of(i + 1) });
	}
	s.reopen();
	assert(s.store.matches.len() == 1 && s.match.started == T + 2 && s.match.now.score[0] == 4);
	assert(stats::of_player(&s.store, &s.match, ann).points == 7);
}

fn void players() @test => @pool()
{
	Sandbox s;
	s.enter("players");
	defer s.leave();
	int ann = s.store.add_player("Ann", T)!!;
	int ben = s.store.add_player("Ben, jr.", T)!!;
	assert(@catch(s.store.add_player("ANN", T)) == store::NAME_TAKEN);
	assert(@catch(s.store.add_player("Player 1", T)) == store::NAME_TAKEN, "that is a guest");
	s.match.start({ .reds = 15, .best_of = 1 }, { ben, ann }, T);
	s.play({ .kind = START });
	s.play({ .kind = MISSED });
	s.play({ .kind = POT, .ball = RED });
	s.store.archive(&s.match);
	s.store.rename_player(ann, "Anna")!!;
	assert(@catch(s.store.rename_player(ben, "Anna")) == store::NAME_TAKEN);
	assert(!s.store.name_is_free("Ann") && !s.store.name_is_free("Ann", except: ben) && s.store.name_is_free("Ann", except: ann), "the old matches have that name");
	s.store.delete_player(ben);
	s.store.save_players()!!;
	s.reopen();
	assert(s.store.profiles.len() == 2 && s.store.name(ann, 0) == "Anna" && s.store.profiles[ben].deleted && s.store.name(ben, 0) == "Ben, jr.");
	assert(s.match.players[1] == ann && s.match.now.score[1] == 1, "a match from before the new name");
	assert(stats::of_player(&s.store, &s.match, ann).points == 1);
	assert(s.store.add_player("Ben, jr.", T)!! == ben && !s.store.profiles[ben].deleted, "a deleted player comes back");
	s.store.rename_player(ann, "Ann")!!;
	assert(s.store.profiles[ann].former.len() == 1 && s.store.profiles[ann].former[0] == "Anna");
	// Without the list of players the matches still have their names.
	file::delete(store::path_of(store::PLAYERS)!!)!!;
	s.reopen();
	assert(s.store.profiles.len() == 2 && s.store.find("Ann") != match::GUEST);
}

fn void damaged_files() @test => @pool()
{
	Sandbox s;
	s.enter("damaged");
	defer s.leave();
	s.match.start({ .reds = 15, .best_of = 3 }, { match::GUEST, match::GUEST }, T);
	s.play({ .kind = START });
	s.play({ .kind = POT, .ball = RED });
	s.play({ .kind = MISSED });
	s.play({ .kind = SAFETY });
	String good = s.file();
	String name = string::tformat("matches/%s", s.match.file);

	// With Windows line ends
	store::write_safely(name, good.treplace("\n", "\r\n"))!!;
	s.reopen();
	assert(s.match.running && s.match.log.len() == 4);

	// As a spreadsheet program saves it: every row with the same number of cells
	DString padded;
	padded.tinit();
	foreach (line : good.tsplit("\n"))
	{
		padded.append(line);
		for (sz cells = store::cells_of(line).len; cells < 15; cells++) padded.append_char(',');
		padded.append_char('\n');
	}
	store::write_safely(name, padded.str_view())!!;
	s.reopen();
	assert(s.match.running && s.match.log.len() == 4);

	// What is before the mistake counts, but the match is not played on, so the file stays as it is.
	store::write_safely(name, good.treplace("safety", "nonsense"))!!;
	s.reopen();
	assert(!s.match.running && s.store.matches.len() == 1 && s.store.matches[0].log.len == 3);
	store::write_safely(name, good.treplace(",red,", ",black,"))!!;
	s.reopen();
	assert(!s.match.running && s.store.matches[0].log.len == 1, "a black cannot be the first ball");
	store::write_safely(name, "")!!;
	s.reopen();
	assert(!s.match.running && s.store.matches.len() == 0);
	store::write_safely(name, "something,else\nframe,turn\n1,2,3\n")!!;
	s.reopen();
	assert(!s.match.running && s.store.matches.len() == 0);
}

fn void times() @test => @pool()
{
	assert(store::time_of(store::date_text(T), store::clock_text(T)) == T);
	assert(store::time_of("yesterday", "") == 0 && store::time_of("not a date", "12:00") == 0);
	assert(store::duration_text(3 * 3600 + 5 * 60 + 9) == "3:05:09" && store::duration_text(-5) == "0:00:00");
}

fn void settings_are_kept() @test => @pool()
{
	Sandbox s;
	s.enter("settings");
	defer s.leave();
	assert(!@ok(store::load_setting("language")));
	store::save_setting("language", "de")!!;
	store::save_setting("other", "with a space")!!;
	store::save_setting("language", "en")!!;
	assert(store::load_setting("language")!! == "en");
	assert(store::load_setting("other")!! == "with a space");
}
