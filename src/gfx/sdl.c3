<* The few SDL3 functions and event structs this program uses. *>
module snooker::gfx::sdl;

alias SdlWindow = void;
alias SdlGlContext = void*;

const uint INIT_VIDEO = 0x20;

const ulong WINDOW_FULLSCREEN = 0x1;
const ulong WINDOW_OPENGL = 0x2;
const ulong WINDOW_RESIZABLE = 0x20;
const ulong WINDOW_HIGH_PIXEL_DENSITY = 0x2000;

// SDL_GLAttr
const CInt GL_DOUBLEBUFFER = 5;
const CInt GL_CONTEXT_MAJOR_VERSION = 17;
const CInt GL_CONTEXT_MINOR_VERSION = 18;
const CInt GL_CONTEXT_PROFILE_MASK = 20;
const CInt GL_CONTEXT_PROFILE_CORE = 0x1;
const CInt GL_CONTEXT_PROFILE_ES = 0x4;

// SDL_EventType
const uint EVENT_QUIT = 0x100;
const uint EVENT_WINDOW_CLOSE_REQUESTED = 0x210;
const uint EVENT_KEY_DOWN = 0x300;
const uint EVENT_TEXT_INPUT = 0x303;
const uint EVENT_MOUSE_MOTION = 0x400;
const uint EVENT_MOUSE_BUTTON_DOWN = 0x401;
const uint EVENT_MOUSE_BUTTON_UP = 0x402;

const char BUTTON_LEFT = 1;

// SDL_Scancode
const uint SCANCODE_1 = 30;
const uint SCANCODE_9 = 38;
const uint SCANCODE_0 = 39;
const uint SCANCODE_RETURN = 40;
const uint SCANCODE_ESCAPE = 41;
const uint SCANCODE_BACKSPACE = 42;
const uint SCANCODE_TAB = 43;
const uint SCANCODE_F11 = 68;
const uint SCANCODE_HOME = 74;
const uint SCANCODE_DELETE = 76;
const uint SCANCODE_END = 77;
const uint SCANCODE_RIGHT = 79;
const uint SCANCODE_LEFT = 80;
const uint SCANCODE_DOWN = 81;
const uint SCANCODE_UP = 82;
const uint SCANCODE_KP_MINUS = 86;
const uint SCANCODE_KP_PLUS = 87;
const uint SCANCODE_KP_ENTER = 88;
const uint SCANCODE_KP_1 = 89;
const uint SCANCODE_KP_9 = 97;

const ushort KMOD_SHIFT = 0x0003;
const ushort KMOD_CTRL = 0x00C0;
const ushort KMOD_ALT = 0x0300;
const ushort KMOD_GUI = 0x0C00;

<* SDL_Event: a 128-byte union, read through the typed views below. *>
struct Event
{
	uint type;
	uint reserved;
	ulong timestamp;
	char[112] padding;
}
$assert(Event::size == 128);

struct KeyboardEvent
{
	uint type;
	uint reserved;
	ulong timestamp;
	uint window_id;
	uint which;
	uint scancode;
	uint key;
	ushort mod;
	ushort raw;
	bool down;
	bool repeat;
}

struct TextInputEvent
{
	uint type;
	uint reserved;
	ulong timestamp;
	uint window_id;
	ZString text;
}

struct MouseMotionEvent
{
	uint type;
	uint reserved;
	ulong timestamp;
	uint window_id;
	uint which;
	uint state;
	float x, y;
	float xrel, yrel;
}

struct MouseButtonEvent
{
	uint type;
	uint reserved;
	ulong timestamp;
	uint window_id;
	uint which;
	char button;
	bool down;
	char clicks;
	char padding;
	float x, y;
}

struct SdlRect
{
	CInt x, y, w, h;
}

extern fn bool init(uint flags) @cname("SDL_Init");
extern fn void quit() @cname("SDL_Quit");
extern fn ZString get_error() @cname("SDL_GetError");
extern fn bool set_app_metadata(ZString name, ZString version, ZString identifier) @cname("SDL_SetAppMetadata");
extern fn ulong get_ticks_ns() @cname("SDL_GetTicksNS");

extern fn bool gl_set_attribute(CInt attr, CInt value) @cname("SDL_GL_SetAttribute");
extern fn SdlGlContext gl_create_context(SdlWindow* window) @cname("SDL_GL_CreateContext");
extern fn bool gl_destroy_context(SdlGlContext context) @cname("SDL_GL_DestroyContext");
extern fn bool gl_set_swap_interval(CInt interval) @cname("SDL_GL_SetSwapInterval");
extern fn bool gl_swap_window(SdlWindow* window) @cname("SDL_GL_SwapWindow");
extern fn void* gl_get_proc_address(ZString name) @cname("SDL_GL_GetProcAddress");

extern fn SdlWindow* create_window(ZString title, CInt w, CInt h, ulong flags) @cname("SDL_CreateWindow");
extern fn void destroy_window(SdlWindow* window) @cname("SDL_DestroyWindow");
extern fn bool get_window_size(SdlWindow* window, CInt* w, CInt* h) @cname("SDL_GetWindowSize");
extern fn bool get_window_size_in_pixels(SdlWindow* window, CInt* w, CInt* h) @cname("SDL_GetWindowSizeInPixels");
extern fn bool set_window_fullscreen(SdlWindow* window, bool fullscreen) @cname("SDL_SetWindowFullscreen");
extern fn ulong get_window_flags(SdlWindow* window) @cname("SDL_GetWindowFlags");
extern fn uint get_primary_display() @cname("SDL_GetPrimaryDisplay");
extern fn bool get_display_bounds(uint display, SdlRect* rect) @cname("SDL_GetDisplayBounds");
extern fn bool set_window_size(SdlWindow* window, CInt w, CInt h) @cname("SDL_SetWindowSize");
extern fn bool start_text_input(SdlWindow* window) @cname("SDL_StartTextInput");
extern fn bool stop_text_input(SdlWindow* window) @cname("SDL_StopTextInput");

extern fn ushort get_mod_state() @cname("SDL_GetModState");
extern fn ZString get_clipboard_text() @cname("SDL_GetClipboardText"); // to be freed with free()
extern fn bool set_clipboard_text(ZString text) @cname("SDL_SetClipboardText");
extern fn void free(void* memory) @cname("SDL_free");

extern fn bool poll_event(Event* event) @cname("SDL_PollEvent");
extern fn bool wait_event_timeout(Event* event, int timeout_ms) @cname("SDL_WaitEventTimeout");

extern fn bool show_cursor() @cname("SDL_ShowCursor");
extern fn bool hide_cursor() @cname("SDL_HideCursor");
