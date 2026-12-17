<* Buttons and the little state they need: what the mouse is on, what was pressed, how far an animation has come. *>
module snooker::app;
import snooker::gfx, snooker::rules, std::math @norecurse;

// Every clickable thing has a number.
const int ID_NOTHING = 0;
const int ID_MENU = 1;
const int ID_UNDO = 2;
const int ID_REDO = 3;
const int ID_END_TURN = 4;
const int ID_FOUL = 5;
const int ID_EXTRA_RED = 6;
const int ID_CLAIM = 7;
const int ID_BREAK_OFF = 8;
const int ID_FORM_CLOSE = 9;
const int ID_MENU_CONCEDE = 10;
const int ID_MENU_RERACK = 11;
const int ID_MENU_NEW = 12;
const int ID_MENU_FULLSCREEN = 13;
const int ID_MENU_QUIT = 14;
const int ID_REDS_LESS = 15;
const int ID_REDS_MORE = 16;
const int ID_FOUL_GO = 17;
const int ID_LOTS = 18;
const int ID_NEXT_FRAME = 19;
const int ID_REMATCH = 20;
const int ID_NEW_MATCH = 21;
const int ID_FRAMES_LESS = 22;
const int ID_FRAMES_MORE = 23;
const int ID_START = 24;
const int ID_BACK = 25;
const int ID_KEY_SHIFT = 26;
const int ID_KEY_SPACE = 27;
const int ID_KEY_BACKSPACE = 28;
const int ID_KEY_CLEAR = 29;
const int ID_KEY_DONE = 30;
// The first number of a group:
const int ID_POT = 40; // + ball (1..7)
const int ID_VALUE = 50; // + points (4..7)
const int ID_AFTER = 60; // + AfterFoul
const int ID_OFFENDER = 70; // + 0, 1
const int ID_PLAYER = 74; // + 0, 1
const int ID_NAME = 78; // + 0, 1
const int ID_BREAKER = 82; // + 0, 1
const int ID_REDS = 86; // + 0..2
const int ID_KNOWN = 90; // + index of a name used before
const int ID_LANGUAGE = 104; // + Language
const int ID_KEY = 110; // + index of a key on the screen keyboard
const int ID_COUNT = 200;

const float HOVER_TIME = 0.08f;

struct Ui
{
	Renderer draw;
	Fonts fonts;
	Input input;
	bool guarded;       // clicks do not count for a moment (App.frame)
	int held;           // the button that went down under the mouse
	float dt;           // seconds since the last frame
	bool animating;     // something still moves: draw another frame
	float[ID_COUNT] hover;
}

fn void Ui.begin(&self, Input* input, float dt)
{
	self.input = *input;
	self.dt = dt;
	self.animating = false;
	if (self.input.pressed) self.held = ID_NOTHING;
}

fn void Ui.end(&self)
{
	if (self.input.released) self.held = ID_NOTHING;
}

<* Moves a value between 0 and 1 to the target at an even pace; the whole way takes the given seconds. *>
fn void Ui.ramp(&self, float* value, float target, float seconds)
{
	if (*value == target) return;
	float step = self.dt / seconds;
	*value = *value < target ? min(target, *value + step) : max(target, *value - step);
	self.animating = true;
}

<* Handles the mouse for a button; true when it was clicked (pressed and let go on it). *>
fn bool Ui.clicked(&self, int id, Rect r, bool enabled = true)
{
	bool over = enabled && r.contains(self.input.x, self.input.y);
	if (over && self.input.pressed && !self.guarded) self.held = id;
	self.ramp(&self.hover[id], over ? 1.0f : 0.0f, HOVER_TIME);
	if (over && self.held == id && self.input.released)
	{
		self.animating = true; // what is on the screen changes
		return true;
	}
	return false;
}

<* The colour of a button as the mouse has it now. *>
fn Color Ui.fill(&self, int id, Color normal, Color hover, Color pressed)
{
	if (self.held == id && self.hover[id] > 0) return pressed;
	return normal.mix(hover, self.hover[id]);
}

fn float Ui.bold(&self, String s, float x, float y, float size, Color c, Align align = LEFT, float width = 0)
{
	if (width > 0) size = self.fonts.bold.fit(s, size, width);
	return self.draw.text(&self.fonts, &self.fonts.bold, s, x, y, size, c, align);
}

fn float Ui.medium(&self, String s, float x, float y, float size, Color c, Align align = LEFT, float width = 0)
{
	if (width > 0) size = self.fonts.medium.fit(s, size, width);
	return self.draw.text(&self.fonts, &self.fonts.medium, s, x, y, size, c, align);
}

<* The y at which a label stands on the same baseline as a number. *>
fn float label_y(float number_y, float number_size, float label_size) => number_y + (number_size - label_size) * 0.345f;

fn bool Ui.button(&self, int id, Rect r, String label, float size, Kind kind = PLAIN, String sub = "", float sub_size = 28, bool enabled = true)
{
	bool hit = self.clicked(id, r, enabled);
	float width = r.w - 32;
	Color c = kind.text;
	Color c2 = kind.text_2;
	if (enabled)
	{
		self.draw.rounded(r, RADIUS, self.fill(id, kind.normal, kind.hover, kind.pressed));
	}
	else
	{
		self.draw.outline(r, RADIUS, 2, LINE_WEAK);
		c = c2 = TEXT_OFF;
	}
	if (sub.len)
	{
		self.bold(label, r.cx(), r.cy() - size * 0.42f, size, c, CENTRE, width);
		self.medium(sub, r.cx(), r.cy() + size * 0.62f, sub_size, c2, CENTRE, width);
		return hit;
	}
	if (kind == CHOSEN)
	{
		// The white ball beside the label; both are centred together.
		size = self.fonts.bold.fit(label, size, width - 36);
		float w = self.fonts.bold.width(label, size);
		float x = r.cx() - (w + 36) * 0.5f;
		self.draw.circle(x + 10, r.cy(), 10, BALL_COLORS[0].base);
		self.bold(label, x + 36, r.cy(), size, c);
		return hit;
	}
	self.bold(label, r.cx(), r.cy(), size, c, CENTRE, width);
	return hit;
}

<* One of several options. *>
fn bool Ui.option(&self, int id, Rect r, String label, float size, bool chosen)
{
	return self.button(id, r, label, size, chosen ? Kind.CHOSEN : Kind.PLAIN);
}

fn void Ui.ball(&self, float x, float y, float radius, Ball ball)
{
	BallColors c = BALL_COLORS[ball.value()];
	self.draw.ball(x, y, radius, c.base, c.crescent);
}

<* A ball with a number in it; not on: smaller by itself, flat and faded into its ground. *>
fn void Ui.numbered_ball(&self, float x, float y, float radius, Ball ball, int number, float size, bool on, Color ground)
{
	BallColors c = BALL_COLORS[ball.value()];
	if (on)
	{
		self.draw.ball(x, y, radius, c.base, c.crescent);
	}
	else
	{
		self.draw.circle(x, y, radius, c.base.mix(ground, 0.66f));
	}
	if (number > 0) self.bold(string::tformat("%d", number), x, y, size, on ? c.numeral : NUMERAL_OFF, CENTRE);
}
