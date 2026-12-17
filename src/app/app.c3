<* The program itself: opens the window, keeps the match and shows the right screen. *>
module snooker::app;
import snooker::rules, snooker::match, snooker::store, snooker::gfx;
import std::io, std::math @norecurse, std::math::random;

enum Screen : char
{
	MAIN,     // the main menu
	PLAYERS,  // profiles and statistics
	SETUP,    // who plays, reds, frames
	GAME,
}

enum Dialog : char
{
	NONE,
	MENU,     // the game menu
	CONCEDE,
	FOUL,
	CHOOSE,   // a player for the new match
	NAME,
	DELETE,   // a profile
}

<* What is entered on the foul form before it is confirmed. *>
struct FoulEntry
{
	int points;
	int reds;
	bool out_of_turn; // by the player who is not at the table: a penalty (3.3(k))
}

struct App
{
	Window window;
	Ui ui;
	Store store;
	Match match;
	Screen screen;
	Dialog dialog;

	// Setup
	int[2] players;        // profiles or GUEST
	Config config;
	int lots;              // side that won the draw (-1: not drawn)

	FoulEntry foul;

	int side;              // whose player is chosen; -1: none, the name is only for the list of players
	int renaming;          // the player who gets another name; GUEST: the name is for a new one
	TextEdit edit;
	bool shift;            // the keyboard on the screen shows capitals

	int page;              // of a long list of players
	Sheet sheet;           // the player whose statistics are shown

	float[2] shown_score;  // counts up to the real score
	float[2] lit;          // how far each player's field is green
	float pot_pop;         // the latest ball of the break growing to its size
	bool save_failed;

	int desk;              // what the desk shows (desk_now())
	ulong desk_since;      // ms
	char last_key;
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
					"Players and matches are saved after every entry in ~/.config/snooker.");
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
	self.store.init();
	self.match.init();
	self.lots = -1;
	self.config = { .reds = 15, .best_of = 5 };
	self.players = { match::GUEST, match::GUEST };
	self.sheet.player = match::GUEST;
	@pool()
	{
		language = language_by_code(store::load_setting("language") ?? "") ?? system_language();
	};
	if (catch err = self.store.load(&self.match)) io::eprintfn("The saved players and matches could not be read: %s", err);
	if (self.match.running) self.take_over_settings();
	self.desk = self.desk_now();
	self.snap();
}

fn void App.destroy(&self)
{
	self.match.free();
	self.store.free();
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
		bool happened = self.window.poll(moving ? 0 : self.ui.sleep());
		ulong now = gfx::now_ms();
		if (!happened && !moving && (!self.ui.wake || now < self.ui.wake)) continue;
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
	self.ui.typed = self.window.typed;
	char key = self.ui.input.key;
	if (key)
	{
		// The same for a key that was pressed twice; another one is meant for what is there now.
		if (key == self.last_key && self.ui.guarded) self.ui.input.key = 0;
		self.last_key = key;
	}
	if (self.ui.input.key == gfx::KEY_F11)
	{
		self.ui.input.key = 0;
		self.window.set_fullscreen(!self.window.fullscreen);
		self.ui.animating = true;
	}
	self.animate();
	switch (self.dialog)
	{
		case CHOOSE: self.choose_page();
		case NAME: self.name_page();
		default:
			switch (self.screen)
			{
				case MAIN: self.main_menu();
				case PLAYERS: self.players_page();
				case SETUP: self.setup_page();
				case GAME: self.game_page();
			}
	}
	self.ui.end();
	self.ui.draw.flush();
}

fn void App.game_page(&self)
{
	if (self.match.now.phase == RACKED && self.dialog == NONE)
	{
		self.rack_screen();
		return;
	}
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
	if (catch err = store::save_setting("language", l.code)) io::eprintfn("The language could not be saved: %s", err);
}

fn void App.show(&self, Screen screen)
{
	self.screen = screen;
	self.open_dialog(NONE);
}

fn void App.open_dialog(&self, Dialog d)
{
	self.dialog = d;
	self.ui.animating = true;
}

fn void App.close_dialog(&self) => self.open_dialog(NONE);

<* The strip of a page outside a match, with the way back to the main menu. *>
fn void App.page_strip(&self, String title)
{
	self.ui.draw.band(0, STRIP_H, PAGE);
	self.ui.bold(title, LEFT_X, 48, 44, TEXT);
	self.save_warning();
	if (self.ui.button(Id.MAIN_MENU, STRIP_BUTTON, tr(MAIN_MENU), 32, enabled: self.dialog == NONE, key: gfx::KEY_ESCAPE)) self.show(MAIN);
}

fn void App.save_warning(&self)
{
	if (self.save_failed) self.ui.medium(tr(CANNOT_SAVE), 620, 48, 34, WARNING, width: 720);
}

// ---------------------------------------------------------------------------------------------
// The match

<* The player on a side of the board. *>
fn String App.name(&self, int side) => self.name_of(self.match.players[side], side);

<* Who has no profile is "Player 1" or "Player 2" in whatever language is set. *>
fn String App.name_of(&self, int player, int side)
{
	if (player != match::GUEST) return self.store.profiles[player].name;
	return tr(side == 0 ? Text.PLAYER_1 : Text.PLAYER_2);
}

<* Plays an action and saves. *>
fn void App.play(&self, Action a)
{
	if (catch self.match.play(a, match::now()))
	{
		io::eprintfn("Not possible by the rules: %s", a.kind.description); // a mistake in the program: no button should do this
		return;
	}
	if (a.kind == POT || a.kind == EXTRA_RED) self.pot_pop = 0;
	if (self.match.now.phase == RACKED) self.snap();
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
	fault err = @catch(self.store.save_match(&self.match));
	self.saved(err);
}

fn void App.save_players(&self)
{
	fault err = @catch(self.store.save_players());
	self.saved(err);
}

fn void App.saved(&self, fault err)
{
	self.ui.animating = true;
	self.save_failed = (bool)err;
	if (err) io::eprintfn("Saving failed: %s", err);
}

<* What undo would take back, in a word or two. In temp memory. *>
fn String App.undo_text(&self)
{
	State* s = &self.match.now;
	if (!self.match.can_undo()) return "";
	Action a = self.match.log[^1].action;
	switch (a.kind)
	{
		case START: return tr(THE_BREAK_OFF);
		case POT:
			int points = s.pot_count > 0 ? s.pots[s.pot_count - 1].points : a.ball.value();
			return say(BALL_AND_POINTS, ball_name(a.ball), points);
		case EXTRA_RED: return say(BALL_AND_POINTS, ball_name(RED), 1);
		case MISSED: return tr(POT_MISSED);
		case SAFETY: return tr(SAFETY);
		case FOUL: return say(WAS_FOUL, (int)a.points);
		case PENALTY: return say(WAS_PENALTY, (int)a.points);
		case CONCEDE: return tr(WAS_CONCESSION);
		case CLAIM: return tr(WAS_CLAIM);
		case RERACK: return tr(WAS_RERACK);
		case DRAW: return tr(WAS_DRAW);
		case NEXT: return say(WAS_NEXT, s.frame);
	}
}

<* The setup screen starts with what the latest match was set to. *>
fn void App.take_over_settings(&self)
{
	self.config = self.match.config;
	self.players = self.match.players;
	foreach (&p : self.players) if (*p != match::GUEST && self.store.profiles[*p].deleted) *p = match::GUEST;
}

<* The match before stays in the statistics, finished or not. *>
fn void App.start_match(&self)
{
	self.store.archive(&self.match);
	self.match.start(self.config, self.players, match::now());
	self.lots = -1;
	self.show(GAME);
	self.snap();
	self.save();
}

<* To the setup screen; the present match stays until the new one is started. *>
fn void App.new_match(&self)
{
	if (self.match.running) self.take_over_settings();
	self.lots = -1;
	self.show(SETUP);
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
