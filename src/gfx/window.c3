<* The window with its OpenGL context, and the mouse (and, if there is one, the keyboard). *>
module snooker::gfx;
import snooker::gfx::sdl, opengl, std::io;

faultdef WINDOW_FAILED;

const uint CURSOR_HIDE_MS = 6000; // a still mouse disappears after this time

struct Input
{
	float x, y;       // mouse position in layout units
	bool pressed;     // left button went down / up in this frame
	bool released;
	bool escape, enter, backspace; // keys; everything works without them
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
	self.last_motion = now_ms();
	if (self.cursor_hidden) sdl::show_cursor();
	self.cursor_hidden = false;
}

<*
 Collects the input for one frame; with wait, sleeps until there is any. Returns whether there was something. A button
 going down or up ends the frame's input, so that two quick clicks are never mistaken for one.
*>
fn bool Window.poll(&self, bool wait)
{
	self.input.pressed = self.input.released = false;
	self.input.escape = self.input.enter = self.input.backspace = false;
	self.input.text_len = 0;
	if (wait && !sdl::wait_event_timeout(null, 1000))
	{
		if (!self.cursor_hidden && now_ms() - self.last_motion > CURSOR_HIDE_MS)
		{
			sdl::hide_cursor();
			self.cursor_hidden = true;
		}
		return false;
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
				self.set_mouse(m.x, m.y);
			case sdl::EVENT_MOUSE_BUTTON_DOWN:
			case sdl::EVENT_MOUSE_BUTTON_UP:
				sdl::MouseButtonEvent* b = (sdl::MouseButtonEvent*)&e;
				if (b.button != sdl::BUTTON_LEFT) break;
				self.set_mouse(b.x, b.y);
				self.input.pressed = b.down;
				self.input.released = !b.down;
				return true;
			case sdl::EVENT_KEY_DOWN:
				sdl::KeyboardEvent* k = (sdl::KeyboardEvent*)&e;
				switch (k.scancode)
				{
					case sdl::SCANCODE_ESCAPE: self.input.escape = true;
					case sdl::SCANCODE_RETURN: self.input.enter = true;
					case sdl::SCANCODE_BACKSPACE: self.input.backspace = true;
					case sdl::SCANCODE_F11: self.set_fullscreen(!self.fullscreen);
				}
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
	if (on) { sdl::start_text_input(self.handle); } else { sdl::stop_text_input(self.handle); }
}

fn void Window.swap(&self) => sdl::gl_swap_window(self.handle);
