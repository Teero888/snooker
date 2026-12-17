<* The window with its OpenGL context, and the mouse (and, if there is one, the keyboard). *>
module snooker::gfx;
import snooker::gfx::sdl, opengl, std::io, std::math;

faultdef WINDOW_FAILED;

const uint CURSOR_HIDE_MS = 6000; // a still mouse disappears after this time
const float JITTER = 3;           // a mouse that moves less than this stands still

// Keys that are not a letter, a digit, '+' or '-'
const char KEY_LEFT = 1;
const char KEY_RIGHT = 2;
const char KEY_UP = 3;
const char KEY_DOWN = 4;
const char KEY_F11 = 5;
const char KEY_HOME = 6;
const char KEY_END = 7;
const char KEY_BACKSPACE = 8;
const char KEY_TAB = 9;
const char KEY_ENTER = 13;
const char KEY_ESCAPE = 27;
const char KEY_DELETE = 127;

struct Input
{
	float x, y;       // mouse position in layout units
	bool pressed;     // left button went down / up in this frame
	bool released;
	char clicks;      // 2 for the press of a double click, and so on
	char key;         // the key that went down: a capital letter, a digit, '+', '-' or one of KEY_*; 0: none
	char ctrl_key;    // the same for a key pressed together with Ctrl: no button has one
	bool shift;       // Shift was held with the key or the mouse button
	ulong rests;      // ms; since when the mouse stands still; 0: it was clicked since, or is hidden
	char[64] text;    // typed characters
	int text_len;
}

struct Window
{
	sdl::SdlWindow* handle;
	sdl::SdlGlContext context;
	bool gles;
	int fb_w, fb_h;
	float density;       // pixels per window unit
	bool fullscreen;
	int windowed_w, windowed_h; // size outside full screen
	bool closing;
	bool cursor_hidden;
	ulong last_motion;   // ms
	float rest_x, rest_y; // where the mouse stood still last, in window units
	bool typed;          // a key was pressed: there is a keyboard
	bool writing;        // text is wanted: keys held down repeat where that makes sense
	Input input;
}

fn ulong now_ms() => sdl::get_ticks_ns() / 1_000_000;

fn void? Window.open(&self, String title, int w, int h, bool fullscreen) => @pool()
{
	*self = { .fullscreen = fullscreen };
	sdl::set_app_metadata("Snooker Scoreboard", "0.1.0", "snooker-scoreboard");
	if (!sdl::init(sdl::INIT_VIDEO)) return self.fail()~;
	self.windowed_w = w;
	self.windowed_h = h;
	// Full size from the start: without a window manager (a bare X server on the wall) nobody else enlarges it.
	sdl::SdlRect screen;
	if (fullscreen && sdl::get_display_bounds(sdl::get_primary_display(), &screen))
	{
		w = screen.w;
		h = screen.h;
	}
	// OpenGL 3.3, or on small computers without it (Raspberry Pi) OpenGL ES 3.0
	for (int attempt = 0; attempt < 2 && !self.context; attempt++)
	{
		self.gles = attempt == 1;
		sdl::gl_set_attribute(sdl::GL_CONTEXT_MAJOR_VERSION, 3);
		sdl::gl_set_attribute(sdl::GL_CONTEXT_MINOR_VERSION, self.gles ? 0 : 3);
		sdl::gl_set_attribute(sdl::GL_CONTEXT_PROFILE_MASK, self.gles ? sdl::GL_CONTEXT_PROFILE_ES : sdl::GL_CONTEXT_PROFILE_CORE);
		sdl::gl_set_attribute(sdl::GL_DOUBLEBUFFER, 1);
		ulong flags = sdl::WINDOW_OPENGL | sdl::WINDOW_RESIZABLE | sdl::WINDOW_HIGH_PIXEL_DENSITY;
		if (fullscreen) flags |= sdl::WINDOW_FULLSCREEN;
		self.handle = sdl::create_window(title.zstr_tcopy(), w, h, flags);
		if (!self.handle) continue;
		self.context = sdl::gl_create_context(self.handle);
		if (!self.context)
		{
			sdl::destroy_window(self.handle);
			self.handle = null;
		}
	}
	if (!self.context) return self.fail()~;
	sdl::gl_set_swap_interval(1);
	if (catch opengl::init((GLLoadFn)&sdl::gl_get_proc_address)) return self.fail()~;
	self.last_motion = now_ms();
	self.measure();
}

fn fault Window.fail(&self)
{
	io::eprintfn("Cannot open a window with OpenGL 3.3 or OpenGL ES 3.0: %s", sdl::get_error());
	self.close();
	return WINDOW_FAILED;
}

fn void Window.close(&self)
{
	if (self.context) sdl::gl_destroy_context(self.context);
	if (self.handle) sdl::destroy_window(self.handle);
	self.context = null;
	self.handle = null;
	sdl::quit();
}

fn void Window.measure(&self)
{
	CInt w, h;
	sdl::get_window_size(self.handle, &w, &h);
	sdl::get_window_size_in_pixels(self.handle, &self.fb_w, &self.fb_h);
	self.density = w > 0 ? (float)self.fb_w / w : 1;
	self.fullscreen = (sdl::get_window_flags(self.handle) & sdl::WINDOW_FULLSCREEN) != 0;
}

fn void Window.set_fullscreen(&self, bool on)
{
	sdl::set_window_fullscreen(self.handle, on);
	if (!on) sdl::set_window_size(self.handle, self.windowed_w, self.windowed_h);
	self.fullscreen = on;
}

fn void Window.set_mouse(&self, float x, float y)
{
	float scale = min(self.fb_w / PAGE_W, self.fb_h / PAGE_H);
	if (scale <= 0) return;
	self.input.x = (x * self.density - (self.fb_w - PAGE_W * scale) * 0.5f) / scale;
	self.input.y = (y * self.density - (self.fb_h - PAGE_H * scale) * 0.5f) / scale;
}

<* The mouse has moved; its cursor comes back. *>
fn void Window.moved(&self, float x, float y)
{
	self.set_mouse(x, y);
	if (math::abs(x - self.rest_x) + math::abs(y - self.rest_y) <= JITTER) return;
	self.rest_x = x;
	self.rest_y = y;
	self.last_motion = self.input.rests = now_ms();
	self.show_cursor();
}

fn void Window.show_cursor(&self)
{
	if (self.cursor_hidden) sdl::show_cursor();
	self.cursor_hidden = false;
}

<* The key as the buttons know it. Letters go by what is printed on them, digits by where they are. *>
fn char key_of(uint scancode, uint keycode) @private
{
	if (scancode >= sdl::SCANCODE_1 && scancode <= sdl::SCANCODE_9) return (char)('1' + scancode - sdl::SCANCODE_1);
	if (scancode >= sdl::SCANCODE_KP_1 && scancode <= sdl::SCANCODE_KP_9) return (char)('1' + scancode - sdl::SCANCODE_KP_1);
	switch (scancode)
	{
		case sdl::SCANCODE_RETURN:
		case sdl::SCANCODE_KP_ENTER: return KEY_ENTER;
		case sdl::SCANCODE_ESCAPE: return KEY_ESCAPE;
		case sdl::SCANCODE_BACKSPACE: return KEY_BACKSPACE;
		case sdl::SCANCODE_TAB: return KEY_TAB;
		case sdl::SCANCODE_F11: return KEY_F11;
		case sdl::SCANCODE_HOME: return KEY_HOME;
		case sdl::SCANCODE_END: return KEY_END;
		case sdl::SCANCODE_DELETE: return KEY_DELETE;
		case sdl::SCANCODE_LEFT: return KEY_LEFT;
		case sdl::SCANCODE_RIGHT: return KEY_RIGHT;
		case sdl::SCANCODE_UP: return KEY_UP;
		case sdl::SCANCODE_DOWN: return KEY_DOWN;
		case sdl::SCANCODE_KP_MINUS: return '-';
		case sdl::SCANCODE_KP_PLUS: return '+';
	}
	if (keycode >= 'a' && keycode <= 'z') return (char)(keycode - 'a' + 'A');
	if (keycode == '-') return '-';
	if (keycode == '+' || keycode == '=') return '+'; // the same key on an English keyboard
	return 0;
}

fn bool repeats(char key) @private => key == KEY_LEFT || key == KEY_RIGHT || key == KEY_BACKSPACE || key == KEY_DELETE;

<*
 Collects the input for one frame; sleeps until there is any, but at most the given time (ms). Returns whether something
 has to be drawn again. A button or a key going down ends the frame's input, so that two quick clicks are never mistaken
 for one.
*>
fn bool Window.poll(&self, uint timeout)
{
	self.input.pressed = self.input.released = false;
	self.input.key = self.input.ctrl_key = 0;
	self.input.text_len = 0;
	if (timeout && !sdl::wait_event_timeout(null, (int)timeout))
	{
		if (self.cursor_hidden || now_ms() - self.last_motion <= CURSOR_HIDE_MS) return false;
		sdl::hide_cursor();
		self.cursor_hidden = true;
		self.input.rests = 0;
		return true;
	}
	self.measure();
	bool happened = false;
	sdl::Event e;
	while (sdl::poll_event(&e))
	{
		happened = true;
		switch (e.type)
		{
			case sdl::EVENT_QUIT:
			case sdl::EVENT_WINDOW_CLOSE_REQUESTED:
				self.closing = true;
			case sdl::EVENT_MOUSE_MOTION:
				sdl::MouseMotionEvent* m = (sdl::MouseMotionEvent*)&e;
				self.moved(m.x, m.y);
			case sdl::EVENT_MOUSE_BUTTON_DOWN:
			case sdl::EVENT_MOUSE_BUTTON_UP:
				sdl::MouseButtonEvent* b = (sdl::MouseButtonEvent*)&e;
				if (b.button != sdl::BUTTON_LEFT) break;
				self.set_mouse(b.x, b.y);
				self.show_cursor();
				self.last_motion = now_ms();
				self.input.rests = 0;
				self.input.pressed = b.down;
				self.input.released = !b.down;
				self.input.clicks = b.clicks;
				self.input.shift = (sdl::get_mod_state() & sdl::KMOD_SHIFT) != 0;
				return true;
			case sdl::EVENT_KEY_DOWN:
				sdl::KeyboardEvent* k = (sdl::KeyboardEvent*)&e;
				self.typed = true;
				if (k.mod & (sdl::KMOD_ALT | sdl::KMOD_GUI)) break;
				char key = key_of(k.scancode, k.key);
				if (!key || (k.repeat && !(self.writing && repeats(key)))) break;
				if (k.mod & sdl::KMOD_CTRL) { self.input.ctrl_key = key; } else { self.input.key = key; }
				self.input.shift = (k.mod & sdl::KMOD_SHIFT) != 0;
				self.input.rests = 0;
				return true;
			case sdl::EVENT_TEXT_INPUT:
				sdl::TextInputEvent* t = (sdl::TextInputEvent*)&e;
				String s = t.text.str_view();
				if (self.input.text_len + s.len <= self.input.text.len)
				{
					self.input.text[self.input.text_len : s.len] = s[..];
					self.input.text_len += (int)s.len;
				}
			default:
				break;
		}
	}
	return happened;
}

fn void Window.want_text(&self, bool on)
{
	self.writing = on;
	if (on) { sdl::start_text_input(self.handle); } else { sdl::stop_text_input(self.handle); }
}

fn void set_clipboard(String text) => @pool()
{
	sdl::set_clipboard_text(text.zstr_tcopy());
}

<* In temp memory; empty if there is no text. *>
fn String clipboard()
{
	ZString text = sdl::get_clipboard_text();
	if (!text) return "";
	defer sdl::free(text);
	return text.str_view().tcopy();
}

fn void Window.swap(&self) => sdl::gl_swap_window(self.handle);
