<* Buttons and the little state they need: what the mouse is on, what was pressed, how far an animation has come. *>
module snooker::app;
import snooker::gfx, std::math @norecurse;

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
const int ID_DIALOG_CLOSE = 9;
const int ID_MENU_CONCEDE = 10;
const int ID_MENU_RERACK = 11;
const int ID_MENU_NEW = 12;
const int ID_MENU_FULLSCREEN = 13;
const int ID_MENU_QUIT = 14;
const int ID_REDS_LESS = 15;
const int ID_REDS_MORE = 16;
const int ID_FRAME_ENDS = 17;
const int ID_PENALTY_GO = 18;
const int ID_LOTS = 19;
const int ID_NEXT_FRAME = 20;
const int ID_REMATCH = 21;
const int ID_NEW_MATCH = 22;
const int ID_FRAMES_LESS = 23;
const int ID_FRAMES_MORE = 24;
const int ID_START = 25;
const int ID_BACK = 26;
const int ID_KEY_SHIFT = 27;
const int ID_KEY_SPACE = 28;
const int ID_KEY_BACKSPACE = 29;
const int ID_KEY_CLEAR = 30;
const int ID_KEY_DONE = 31;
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
const int ID_KEY = 110; // + index of a key on the screen keyboard
const int ID_COUNT = 200;

enum Style : char (Color top, Color bottom, Color text)
{
	PLAIN { GREY_TOP, GREY_BOTTOM, IVORY },
	GO    { GREEN_TOP, GREEN_BOTTOM, IVORY },
	STOP  { RED_TOP, RED_BOTTOM, IVORY },
}

struct Ui
{
	Renderer draw;
	Fonts fonts;
	Input input;
	bool active;        // whether the mouse works on what is drawn now (not under a dialog)
	int held;           // the button that went down under the mouse
	float dt;           // seconds since the last frame
	bool animating;     // something still moves: draw another frame
	float[ID_COUNT] hover;
	float[ID_COUNT] press;
}

fn void Ui.begin(&self, Input* input, float dt)
{
	self.input = *input;
	self.dt = dt;
	self.animating = false;
	self.active = true;
	if (self.input.pressed) self.held = ID_NOTHING;
}

fn void Ui.end(&self)
{
	if (self.input.released) self.held = ID_NOTHING;
}

<* Moves a value towards its target, quickly at first. *>
fn void Ui.approach(&self, float* value, float target, float speed)
{
	float gap = target - *value;
	if (gap == 0) return;
	if (math::abs(gap) < 0.004f)
	{
		*value = target;
		return;
	}
	*value += gap * min(1.0f, self.dt * speed);
	self.animating = true;
}

<* Handles the mouse for a button; true when it was clicked (pressed and let go on it). *>
fn bool Ui.clicked(&self, int id, Rect r, bool enabled = true)
{
	bool over = self.active && enabled && r.contains(self.input.x, self.input.y);
	if (over && self.input.pressed) self.held = id;
	bool held = over && self.held == id;
	self.approach(&self.hover[id], over ? 1.0f : 0.0f, 18);
	self.approach(&self.press[id], held && !self.input.released ? 1.0f : 0.0f, 30);
	if (held && self.input.released)
	{
		self.animating = true; // what is on the screen changes
		return true;
	}
	return false;
}

fn float Ui.text(&self, Font* font, String s, float x, float y, float size, Color c, Align align = LEFT, float tracking = 0)
{
	return self.draw.text(&self.fonts, font, s, x, y, size, c, align, tracking);
}

<* Small spaced capitals above or beside a value. *>
fn void Ui.caption(&self, String s, float x, float y, Align align = LEFT, Color c = MUTED, float size = 22)
{
	self.text(&self.fonts.label, s, x, y, size, c, align, 2);
}

<* The background of a button, lighter under the mouse and a little smaller while pressed. Returns its drawn area. *>
fn Rect Ui.face(&self, int id, Rect r, Color top, Color bottom, float radius = 16)
{
	float h = self.hover[id];
	Rect f = r.grow(-3 * self.press[id]);
	self.draw.glow({ f.x, f.y + 6, f.w, f.h }, radius, 12, SHADOW.fade(0.7f));
	self.draw.rounded_graded(f, radius, top.mix(IVORY, 0.14f * h), bottom.mix(IVORY, 0.10f * h));
	self.draw.outline(f, radius, 1.5f, IVORY.fade(0.10f + 0.25f * h));
	return f;
}

fn bool Ui.button(&self, int id, Rect r, String label, Style style = PLAIN, String sub = "", bool enabled = true, float size = 34)
{
	bool hit = self.clicked(id, r, enabled);
	if (!enabled)
	{
		self.draw.rounded(r, 16, PANEL_TOP);
		self.draw.outline(r, 16, 1.5f, PANEL_LINE);
		self.text(&self.fonts.label, label, r.cx(), r.cy(), size, FAINT, CENTRE);
		return false;
	}
	Rect f = self.face(id, r, style.top, style.bottom);
	size = self.fonts.label.fit(label, size, f.w - 28);
	if (sub.len == 0)
	{
		self.text(&self.fonts.label, label, f.cx(), f.cy(), size, style.text, CENTRE);
		return hit;
	}
	float small = self.fonts.text.fit(sub, max(size * 0.62f, 22.0f), f.w - 28);
	self.text(&self.fonts.label, label, f.cx(), f.cy() - size * 0.42f, size, style.text, CENTRE);
	self.text(&self.fonts.text, sub, f.cx(), f.cy() + size * 0.62f, small, style.text.fade(0.75f), CENTRE);
	return hit;
}

<* One of several choices; the chosen one has a gold frame. *>
fn bool Ui.choice(&self, int id, Rect r, String label, bool chosen, float size = 34)
{
	bool hit = self.clicked(id, r);
	Rect f = self.face(id, r, chosen ? ACTIVE_TOP : GREY_TOP, chosen ? ACTIVE_BOTTOM : GREY_BOTTOM);
	if (chosen) self.draw.outline(f, 16, 4, GOLD);
	size = self.fonts.label.fit(label, size, f.w - 28);
	self.text(&self.fonts.label, label, f.cx(), f.cy(), size, chosen ? IVORY : MUTED, CENTRE);
	return hit;
}
