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

<* What is entered in the foul dialog before it is confirmed. *>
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
	float[2] at_table;     // how far each panel is lit
	float pot_pop;         // the latest ball of the break growing to its size
	int shown_pots;
	DString message;       // what happened last
	bool save_failed;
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
	self.message.init(mem);
	match::load_names(&self.known_names);
	self.match.init();
	self.lots = -1;
	self.config = { .reds = 15, .best_of = 5 };
	self.names = { "Player 1".copy(mem), "Player 2".copy(mem) };
	if (catch err = self.match.load())
	{
		// No match yet is the normal case at the first start.
		if (err != io::FILE_NOT_FOUND) io::eprintfn("The saved match could not be read: %s", err);
	}
	if (self.match.running)
	{
		self.screen = GAME;
		self.take_over_settings();
		self.message.append("Welcome back");
	}
	self.snap();
}

fn void App.destroy(&self)
{
	foreach (n : self.known_names) free(n);
	self.known_names.free();
	free(self.names[0]);
	free(self.names[1]);
	self.message.free();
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

fn void App.frame(&self, float dt)
{
	self.ui.begin(&self.window.input, dt);
	self.ui.draw.begin(self.window.fb_w, self.window.fb_h);
	self.ui.draw.background(BG_TOP, BG_BOTTOM);
	self.shortcuts();
	self.animate();
	self.ui.active = self.dialog == NONE;
	switch (self.screen)
	{
		case SETUP:
			self.setup_screen();
		case GAME:
			switch (self.match.now.phase)
			{
				case RACKED:
					self.rack_screen();
				case DRAWING_LOTS:
				case FRAME_OVER:
				case MATCH_OVER:
					self.ui.active = false;
					self.game_screen();
					self.ui.active = self.dialog == NONE;
					self.result_dialog();
				case PLAYING:
					self.game_screen();
			}
	}
	self.ui.active = true;
	switch (self.dialog)
	{
		case NONE: break;
		case MENU: self.menu_dialog();
		case CONCEDE: self.concede_dialog();
		case FOUL: self.foul_dialog();
		case NAME: self.name_dialog();
	}
	self.ui.end();
	self.ui.draw.flush();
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

fn String App.name(&self, int player) => self.match.names[player];

<* Plays an action, notes what happened and saves. *>
fn void App.play(&self, Action a)
{
	State* s = &self.match.now;
	@pool()
	{
		String text = self.describe(a);
		if (catch self.match.play(a)) return;
		self.message.clear();
		self.message.append(text);
	};
	if (a.kind == POT || a.kind == EXTRA_RED) self.pot_pop = 0;
	if (s.phase == RACKED) self.snap();
	self.lots = -1;
	self.save();
}

fn void App.undo(&self)
{
	Action? a = self.match.undo();
	if (catch a) return;
	self.message.clear();
	self.message.appendf("Taken back: %s", self.describe(a));
	self.lots = -1;
	self.snap();
	self.save();
}

fn void App.redo(&self)
{
	if (self.match.undone.len() == 0) return;
	String text = self.describe(self.match.undone[^1]);
	if (catch self.match.redo()) return;
	self.message.clear();
	self.message.append(text);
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

<* Says in a few words what an action does to the present state. In temp memory. *>
fn String App.describe(&self, Action a)
{
	State* s = &self.match.now;
	String striker = self.name(s.striker);
	String other = self.name(s.opponent());
	switch (a.kind)
	{
		case START: return string::tformat("%s broke off", striker);
		case POT:
			int points = s.pot_value(a.ball);
			if (points != a.ball.value()) return string::tformat("Free ball (%s) potted: +%d", a.ball.label.to_lower_tcopy(), points);
			return string::tformat("%s potted: +%d", a.ball.label, points);
		case EXTRA_RED: return "Another red in the same stroke: +1";
		case END_TURN:
			if (s.break_points > 0) return string::tformat("%s made a break of %d", striker, s.break_points);
			return string::tformat("%s did not score", striker);
		case FOUL:
			String what = string::tformat("Foul by %s: +%d for %s", striker, (int)a.points, other);
			if (s.only_black()) return what;
			switch (a.after)
			{
				case OPPONENT: return what;
				case FREE_BALL: return what.tconcat(", free ball");
				case PLAY_AGAIN: return string::tformat("%s, %s plays again", what, striker);
				case REPLACED: return what.tconcat(", balls replaced");
				case AWARD: return what.tconcat(", frame awarded");
			}
		case PENALTY: return string::tformat("Penalty against %s: +%d for %s", other, (int)a.points, striker);
		case CONCEDE: return string::tformat("%s conceded", self.name(a.player));
		case CLAIM: return string::tformat("%s claimed the frame", striker);
		case RERACK: return s.respotted ? "Stalemate: black spotted again" : "Stalemate: frame restarted";
		case DRAW: return string::tformat("%s starts on the black", self.name(a.player));
		case NEXT: return "Next frame";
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
		if (!self.is_default_name(self.names[i])) match::remember_name(&self.known_names, self.names[i]);
	}
	if (catch err = match::save_names(&self.known_names)) io::eprintfn("The names could not be saved: %s", err);
	self.screen = GAME;
	self.message.clear();
	self.snap();
	self.save();
}

fn bool App.is_default_name(&self, String name) => name == "Player 1" || name == "Player 2";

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
		self.at_table[i] = s.striker == i ? 1 : 0;
	}
	self.pot_pop = 1;
}

fn void App.animate(&self)
{
	State* s = &self.match.now;
	for (int i = 0; i < 2; i++)
	{
		self.ui.approach(&self.shown_score[i], s.score[i], 9);
		self.ui.approach(&self.at_table[i], s.striker == i && s.phase == PLAYING ? 1.0f : 0.0f, 12);
	}
	self.ui.approach(&self.pot_pop, 1, 12);
}
