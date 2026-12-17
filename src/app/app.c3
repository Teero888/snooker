<* The program itself: opens the window, keeps the match and shows the right screen. *>
module snooker::app;
import snooker::rules, snooker::match, snooker::gfx;
import std::io, std::collections::list, std::math @norecurse, std::math::random;

enum Screen : char
{
	SETUP,  // names, reds, frames
	GAME,
}

enum Dialog : char
{
	NONE,
	MENU,
	CONCEDE,
	FOUL,
	NAME,
}

<* What is entered on the foul form before it is confirmed. *>
struct FoulEntry
{
	int points;
	int reds;
	bool out_of_turn; // by the player who is not at the table: a penalty (3.3(k))
}

const int NAME_BYTES = 64;

struct App
{
	Window window;
	Ui ui;
	Match match;
	List{String} known_names;
	Screen screen;
	Dialog dialog;

	// Setup
	String[2] names;       // owned
	Config config;
	int lots;              // player who won the draw (-1: not drawn)

	FoulEntry foul;

	int editing;           // whose name is being changed
	char[NAME_BYTES] edit;
	int edit_len;
	bool shift;

	float[2] shown_score;  // counts up to the real score
	float[2] lit;          // how far each player's field is green
	float pot_pop;         // the latest ball of the break growing to its size
	bool save_failed;

	int desk;              // what the desk shows (desk_now())
	ulong desk_since;      // ms
	int last_id;           // the latest button that must not count twice
	ulong last_time;       // ms
}

fn int run(String[] args)
{
	bool fullscreen = true;
	int w = 1600;
	int h = 900;
	foreach (arg : args[1..])
	{
		switch (arg)
		{
			case "--windowed":
				fullscreen = false;
			case "--help":
			case "-h":
				io::printn("Snooker scoreboard\n\n  snooker              full screen\n  snooker --windowed   in a window\n\n"
					"The match is saved after every entry in ~/.local/share/snooker and goes on at the next start.");
				return 0;
			default:
				io::eprintfn("Unknown option %s (see --help)", arg);
				return 2;
		}
	}
	App* app = mem::new(App);
	defer free(app);
	if (catch app.window.open("Snooker", w, h, fullscreen)) return 1;
	defer app.window.close();
	if (catch err = app.init())
	{
		io::eprintfn("Cannot start: %s", err);
		return 1;
	}
	defer app.destroy();
	app.loop();
	return 0;
}

fn void? App.init(&self)
{
	self.ui.draw.init(self.window.gles)!;
	self.ui.fonts.init()!;
	self.known_names.init(mem);
	match::load_names(&self.known_names);
	self.match.init();
	self.lots = -1;
	self.config = { .reds = 15, .best_of = 5 };
	self.names = { Text.PLAYER_1.en.copy(mem), Text.PLAYER_2.en.copy(mem) };
	@pool()
	{
		language = language_by_code(match::load_setting("language") ?? "") ?? system_language();
	};
	if (catch err = self.match.load())
	{
		// No match yet is the normal case at the first start.
		if (err != io::FILE_NOT_FOUND) io::eprintfn("The saved match could not be read: %s", err);
	}
	if (self.match.running)
	{
		self.screen = GAME;
		self.take_over_settings();
	}
	self.desk = self.desk_now();
	self.snap();
}

fn void App.destroy(&self)
{
	foreach (n : self.known_names) free(n);
	self.known_names.free();
	free(self.names[0]);
	free(self.names[1]);
	self.match.free();
	self.ui.fonts.destroy();
	self.ui.draw.destroy();
}

<* Frames are only drawn when something happened or still moves: on a still screen the program sleeps. *>
fn void App.loop(&self)
{
	ulong last = gfx::now_ms();
	bool moving = true;
	while (!self.window.closing)
	{
		bool happened = self.window.poll(!moving);
		if (!happened && !moving) continue;
		ulong now = gfx::now_ms();
		// After a sleep the first step is a small one, not the whole time slept.
		float dt = moving ? min((float)(now - last) / 1000, 0.05f) : 0.016f;
		last = now;
		@pool()
		{
			self.frame(dt);
		};
		self.window.swap();
		moving = self.ui.animating;
	}
}

const ulong DESK_GUARD_MS = 350;
const ulong TWICE_GUARD_MS = 500;

fn void App.frame(&self, float dt)
{
	self.ui.begin(&self.window.input, dt);
	self.ui.draw.begin(self.window.fb_w, self.window.fb_h, PAGE);
	// What has just appeared under the mouse takes no clicks: they were meant for what was there before.
	int desk = self.desk_now();
	ulong now = gfx::now_ms();
	if (desk != self.desk) self.desk_since = now;
	self.desk = desk;
	self.ui.guarded = now - self.desk_since < DESK_GUARD_MS;
	self.shortcuts();
	self.animate();
	if (self.dialog == NAME)
	{
		self.name_page();
	}
	else if (self.screen == SETUP)
	{
		self.setup_strip();
		self.setup_board();
		if (self.dialog == MENU) { self.menu_desk(); } else { self.setup_desk(); }
	}
	else if (self.match.now.phase == RACKED && self.dialog == NONE)
	{
		self.rack_screen();
	}
	else
	{
		self.strip();
		self.board();
		switch (self.dialog)
		{
			case MENU: self.menu_desk();
			case CONCEDE: self.concede_desk();
			case FOUL: self.foul_desk();
			default:
				switch (self.match.now.phase)
				{
					case DRAWING_LOTS: self.lots_desk();
					case FRAME_OVER:
					case MATCH_OVER: self.result_desk();
					default: self.play_desk();
				}
		}
	}
	self.ui.end();
	self.ui.draw.flush();
}

<* A number for what the desk shows, to notice when it becomes something else. *>
fn int App.desk_now(&self) => self.screen.ordinal * 100 + self.dialog.ordinal * 10 + (self.screen == GAME ? self.match.now.phase.ordinal : 0);

<* False for the second click of a double click, where the same button means something new at once. *>
fn bool App.not_twice(&self, int id)
{
	ulong now = gfx::now_ms();
	bool twice = id == self.last_id && now - self.last_time < TWICE_GUARD_MS;
	self.last_id = id;
	self.last_time = now;
	return !twice;
}

fn void App.set_language(&self, Language l)
{
	language = l;
	self.ui.animating = true;
	if (catch err = match::save_setting("language", l.code)) io::eprintfn("The language could not be saved: %s", err);
}

<* Keys for those who have a keyboard at hand; nothing depends on them. *>
fn void App.shortcuts(&self)
{
	if (!self.window.input.escape) return;
	if (self.dialog != NONE)
	{
		self.close_dialog();
	}
	else if (self.window.fullscreen)
	{
		self.window.set_fullscreen(false);
	}
	self.ui.animating = true;
}

fn void App.open_dialog(&self, Dialog d)
{
	self.dialog = d;
	self.ui.animating = true;
}

fn void App.close_dialog(&self)
{
	if (self.dialog == NAME) self.window.want_text(false);
	self.open_dialog(NONE);
}

// ---------------------------------------------------------------------------------------------
// The match

fn String App.name(&self, int player) => shown_name(self.match.names[player]);

<* Who has not been given a name is "Player 1" or "Player 2" in whatever language is set. *>
fn String shown_name(String name)
{
	if (name == Text.PLAYER_1.en || name == Text.PLAYER_1.de) return tr(PLAYER_1);
	if (name == Text.PLAYER_2.en || name == Text.PLAYER_2.de) return tr(PLAYER_2);
	return name;
}

fn bool is_default_name(String name) => shown_name(name) == tr(PLAYER_1) || shown_name(name) == tr(PLAYER_2);

<* Plays an action and saves. *>
fn void App.play(&self, Action a)
{
	State* s = &self.match.now;
	if (catch self.match.play(a)) return;
	if (a.kind == POT || a.kind == EXTRA_RED) self.pot_pop = 0;
	if (s.phase == RACKED) self.snap();
	self.lots = -1;
	self.save();
}

fn void App.undo(&self)
{
	if (catch self.match.undo()) return;
	self.lots = -1;
	self.snap();
	self.save();
}

fn void App.redo(&self)
{
	if (catch self.match.redo()) return;
	self.lots = -1;
	self.snap();
	self.save();
}

fn void App.save(&self)
{
	self.ui.animating = true;
	self.save_failed = false;
	if (catch err = self.match.save())
	{
		io::eprintfn("The match could not be saved: %s", err);
		self.save_failed = true;
	}
}

<* What undo would take back, in a word or two. In temp memory. *>
fn String App.undo_text(&self)
{
	State* s = &self.match.now;
	if (!self.match.can_undo()) return "";
	Action a = self.match.log[^1];
	switch (a.kind)
	{
		case START: return tr(THE_BREAK_OFF);
		case POT:
			int points = s.pot_count > 0 ? s.pots[s.pot_count - 1].points : a.ball.value();
			return say(BALL_AND_POINTS, ball_name(a.ball), points);
		case EXTRA_RED: return say(BALL_AND_POINTS, ball_name(RED), 1);
		case END_TURN: return tr(WAS_END_OF_TURN);
		case FOUL: return say(WAS_FOUL, (int)a.points);
		case PENALTY: return say(WAS_PENALTY, (int)a.points);
		case CONCEDE: return tr(WAS_CONCESSION);
		case CLAIM: return tr(WAS_CLAIM);
		case RERACK: return tr(WAS_RERACK);
		case DRAW: return tr(WAS_DRAW);
		case NEXT: return say(WAS_NEXT, s.frame);
	}
}

<* The setup screen starts with what the current match was set to. *>
fn void App.take_over_settings(&self)
{
	self.config = self.match.config;
	for (int i = 0; i < 2; i++) self.set_name(i, self.match.names[i]);
}

fn void App.set_name(&self, int player, String name)
{
	String copy = name.copy(mem);
	free(self.names[player]);
	self.names[player] = copy;
}

fn void App.start_match(&self)
{
	self.match.start(self.config, self.names[0], self.names[1]);
	for (int i = 1; i >= 0; i--)
	{
		if (!is_default_name(self.names[i])) match::remember_name(&self.known_names, self.names[i]);
	}
	if (catch err = match::save_names(&self.known_names)) io::eprintfn("The names could not be saved: %s", err);
	self.screen = GAME;
	self.snap();
	self.save();
}

<* Back to the setup screen; the present match stays until the new one is started. *>
fn void App.new_match(&self)
{
	self.take_over_settings();
	self.lots = -1;
	self.screen = SETUP;
	self.ui.animating = true;
}

fn int draw_lots() => random::rand(2);

// ---------------------------------------------------------------------------------------------
// Animation

<* Shows the present state at once, without counting or fading. *>
fn void App.snap(&self)
{
	State* s = &self.match.now;
	for (int i = 0; i < 2; i++)
	{
		self.shown_score[i] = s.score[i];
		self.lit[i] = self.lit_player() == i ? 1 : 0;
	}
	self.pot_pop = 1;
}

fn void App.animate(&self)
{
	for (int i = 0; i < 2; i++)
	{
		self.ui.ramp(&self.shown_score[i], self.match.now.score[i], 1 / SCORE_PER_SECOND);
		self.ui.ramp(&self.lit[i], self.lit_player() == i ? 1.0f : 0.0f, 0.18f);
	}
	self.ui.ramp(&self.pot_pop, 1, 0.12f);
}
