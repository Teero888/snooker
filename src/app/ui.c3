<* Buttons and the little state they need: what the mouse is on, what was pressed, how far an animation has come. *>
module snooker::app;
import snooker::gfx, snooker::rules, std::math @norecurse;

// Every clickable thing has a number.
constset Id : inline int
{
	NOTHING,
	// Main menu
	CONTINUE,
	NEW_MATCH,
	PLAYERS,
	FULLSCREEN,
	QUIT,
	LANGUAGE = 6, // + Language
	// A match
	MENU = 8,
	MAIN_MENU,
	FORM_CLOSE,
	BREAK_OFF,
	UNDO,
	REDO,
	MISSED,
	SAFETY,
	FOUL,
	EXTRA_RED,
	CLAIM,
	CONCEDE,
	RERACK,
	LOTS,
	NEXT_FRAME,
	REMATCH,
	REDS_LESS,
	REDS_MORE,
	FOUL_GO,
	POT = 30,      // + ball (1..7)
	VALUE = 34,    // + points (4..7)
	AFTER = 42,    // + AfterFoul
	OFFENDER = 50, // + 0, 1
	PLAYER = 52,   // + 0, 1
	// Setup
	START = 54,
	FRAMES_LESS,
	FRAMES_MORE,
	CHOOSE = 58,   // + 0, 1
	BREAKER = 60,  // + 0, 1
	REDS = 62,     // + 0..2
	// Players
	GUEST = 66,
	NEW_PLAYER,
	RENAME,
	DELETE,
	DELETE_GO,
	PAGE_BACK,
	PAGE_ON,
	LISTED = 80,   // + 0..23
	// Names
	SHIFT = 104,
	SPACE,
	BACKSPACE,
	CLEAR,
	DONE,
	NAME_LINE,
	LETTER = 110,  // + index of a key on the screen keyboard
	COUNT = 170,
}

const float HOVER_TIME = 0.08f;
const ulong TIP_MS = 1000; // a mouse that rests on a button for this long is told its key
const float EDGE = 4;      // the lower edge of a button

struct Ui
{
	Renderer draw;
	Fonts fonts;
	Input input;
	bool guarded;       // clicks do not count for a moment (App.frame)
	int held;           // the button that went down under the mouse
	float dt;           // seconds since the last frame
	bool animating;     // something still moves: draw another frame
	float[Id.COUNT] hover;
	Rect tip_of;        // the button under the mouse
	char tip_key;       // and its key, 0: none
	bool typed;         // a key was pressed at some time
	ulong wake;         // ms; when to draw again without any input, 0: not at all
}

fn void Ui.begin(&self, Input* input, float dt)
{
	self.input = *input;
	self.dt = dt;
	self.animating = false;
	self.tip_key = 0;
	self.wake = 0;
	if (self.input.pressed) self.held = Id.NOTHING;
}

fn void Ui.end(&self)
{
	if (self.input.released) self.held = Id.NOTHING;
	if (!self.tip_key || !self.input.rests) return;
	ulong due = self.input.rests + TIP_MS;
	if (gfx::now_ms() < due)
	{
		self.wake = due;
		return;
	}
	if (self.typed || gfx::keyboard_present()) self.draw_tip(key_name(self.tip_key));
}

<* How long nothing has to be drawn if nothing happens, in ms. *>
fn uint Ui.sleep(&self)
{
	if (!self.wake) return 1000;
	ulong now = gfx::now_ms();
	return self.wake > now ? (uint)min(self.wake - now, 1000ul) : 1;
}

<* The key of the button under the mouse, drawn as one: above the button, or below it at the top of the screen. *>
fn void Ui.draw_tip(&self, String key)
{
	const float H = 48;
	const float MARGIN = 10;
	const float SIZE = 32;
	float w = max(self.fonts.bold.width(key, SIZE) + 32, H);
	float x = math::clamp(self.tip_of.cx() - w * 0.5f, MARGIN + 8, gfx::PAGE_W - MARGIN - 8 - w);
	float y = self.tip_of.y - H - 2 * MARGIN;
	if (y < MARGIN) y = self.tip_of.bottom() + 2 * MARGIN;
	Rect cap = { x, y, w, H };
	self.draw.rounded(cap.grow(MARGIN), RADIUS + 4, POCKET);
	self.draw.rounded(cap, RADIUS, BALL_COLORS[0].crescent);
	cap.h -= EDGE;
	self.draw.rounded(cap, RADIUS, BALL_COLORS[0].base);
	self.bold(key, cap.cx(), cap.cy(), SIZE, BALL_COLORS[0].numeral, CENTRE);
}

<* Moves a value between 0 and 1 to the target at an even pace; the whole way takes the given seconds. *>
fn void Ui.ramp(&self, float* value, float target, float seconds)
{
	if (*value == target) return;
	float step = self.dt / seconds;
	*value = *value < target ? min(target, *value + step) : max(target, *value - step);
	self.animating = true;
}

<* Handles the mouse and the key of a button; true when it was clicked (pressed and let go on it) or its key was pressed. *>
fn bool Ui.clicked(&self, int id, Rect r, bool enabled = true, char key = 0)
{
	bool over = enabled && r.contains(self.input.x, self.input.y);
	if (over && self.input.pressed && !self.guarded) self.held = id;
	self.ramp(&self.hover[id], over ? 1.0f : 0.0f, HOVER_TIME);
	if (over && key) self.tip(r, key);
	bool hit = over && self.held == id && self.input.released;
	if (enabled && key && self.input.key == key)
	{
		self.input.key = 0; // what this button leads to may have something on the same key
		hit = true;
	}
	if (hit) self.animating = true; // what is on the screen changes
	return hit;
}

fn void Ui.tip(&self, Rect r, char key)
{
	self.tip_of = r;
	self.tip_key = key;
}

<*
 The ground of something to click, as the mouse has it now: flat, with a darker lower edge that is gone while it is held
 down. A part of a block is round only where the block is.
*>
fn void Ui.ground(&self, int id, Rect block, Rect part, Color normal, Color hover, Color pressed)
{
	if (self.held == id && self.hover[id] > 0)
	{
		self.draw.rounded_part(block, part, RADIUS, pressed);
		return;
	}
	Color c = normal.mix(hover, self.hover[id]);
	self.draw.rounded_part(block, part, RADIUS, c.mix(POCKET, 0.34f));
	block.h -= EDGE;
	part.h -= EDGE;
	self.draw.rounded_part(block, part, RADIUS, c);
}

fn void Ui.button_ground(&self, int id, Rect r, Kind kind) => self.ground(id, r, r.grow(1 / self.draw.scale), kind.normal, kind.hover, kind.pressed);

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

<* A button that cannot be used now is only an outline; its second line can say why. *>
fn bool Ui.button(&self, int id, Rect r, String label, float size, Kind kind = PLAIN, String sub = "", float sub_size = 28, bool enabled = true, char key = 0)
{
	bool hit = self.clicked(id, r, enabled, key);
	float width = r.w - 32;
	Color c = kind.text;
	Color c2 = kind.text_2;
	if (enabled)
	{
		self.button_ground(id, r, kind);
	}
	else
	{
		self.draw.outline(r, RADIUS, 2, LINE_WEAK);
		c = TEXT_OFF;
		c2 = TEXT_2;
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
fn bool Ui.option(&self, int id, Rect r, String label, float size, bool chosen, char key = 0)
{
	return self.button(id, r, label, size, chosen ? Kind.CHOSEN : Kind.PLAIN, key: chosen ? (char)0 : key);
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
