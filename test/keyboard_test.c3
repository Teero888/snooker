module snooker::keyboard_test;
import snooker::gfx;

const String BUTTONS = `I: Bus=0019 Vendor=0000 Product=0001 Version=0000
N: Name="Power Button"
H: Handlers=kbd event1 
B: KEY=8000 10000000000000 0

`;
const String MOUSE = `I: Bus=0003 Vendor=1111 Product=00a6 Version=0111
N: Name="Fast Mouse"
H: Handlers=event13 mouse1 
B: KEY=1f0000 0 0 0 0

I: Bus=0003 Vendor=1111 Product=00a6 Version=0111
N: Name="Fast Mouse Keyboard"
H: Handlers=sysrq kbd leds event14 
B: KEY=733eff 0 0 483ffff17aff32d febeffdfffefffff fffffffffffffffe

`;
const String KEYBOARD = `I: Bus=0003 Vendor=2222 Product=5002 Version=0111
N: Name="Some Keyboard"
H: Handlers=sysrq kbd leds event4 
B: KEY=1000000000007 ff9f207ac14057ff febeffdfffefffff fffffffffffffffe

`;
const String ITS_MOUSE = `I: Bus=0003 Vendor=2222 Product=5002 Version=0111
N: Name="Some Keyboard Mouse"
H: Handlers=event8 mouse0 
B: KEY=1f0000 0 0 0 0

`;

fn void files_without_a_size() @test => @pool()
{
	assert(gfx::read_to_end("/proc/self/status")!!.contains("Pid:"));
	assert(!@ok(gfx::read_to_end("/proc/there is no such file")));
}

fn void only_real_keyboards_count() @test => @pool()
{
	assert(!gfx::lists_keyboard(""));
	assert(!gfx::lists_keyboard(BUTTONS));
	assert(!gfx::lists_keyboard(BUTTONS.tconcat(MOUSE)), "a mouse that pretends to have keys");
	assert(gfx::lists_keyboard(BUTTONS.tconcat(KEYBOARD)));
	assert(gfx::lists_keyboard(KEYBOARD.tconcat(ITS_MOUSE)), "a keyboard that pretends to be a mouse");
	assert(gfx::lists_keyboard(MOUSE.tconcat(KEYBOARD).tconcat(ITS_MOUSE)));
}
