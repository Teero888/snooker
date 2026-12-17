module snooker::app;
import snooker::gfx, snooker::rules;

const Color BG_TOP = gfx::hex(0x16241e);
const Color BG_BOTTOM = gfx::hex(0x070c0a);
const Color PANEL_TOP = gfx::hex(0x182620);
const Color PANEL_BOTTOM = gfx::hex(0x101a16);
const Color PANEL_LINE = gfx::hex(0x2b3d35);
const Color ACTIVE_TOP = gfx::hex(0x1f5a41);
const Color ACTIVE_BOTTOM = gfx::hex(0x123527);
const Color IVORY = gfx::hex(0xf6f0de);
const Color MUTED = gfx::hex(0x9db0a6);
const Color FAINT = gfx::hex(0x5c7067);
const Color GOLD = gfx::hex(0xe3bd62);
const Color GREEN_TOP = gfx::hex(0x2a8a60);
const Color GREEN_BOTTOM = gfx::hex(0x1b6446);
const Color RED_TOP = gfx::hex(0xc0453a);
const Color RED_BOTTOM = gfx::hex(0x8c2a24);
const Color GREY_TOP = gfx::hex(0x2c3d36);
const Color GREY_BOTTOM = gfx::hex(0x1f2d27);
const Color WARNING = gfx::hex(0xf09a6a);
const Color SHADOW = gfx::hex(0x000000, 150);
const Color CUE_BALL = gfx::hex(0xf4efe0);

fn Color ball_color(Ball ball)
{
	switch (ball)
	{
		case NONE: return CUE_BALL;
		case RED: return gfx::hex(0xc4121f);
		case YELLOW: return gfx::hex(0xf4c20d);
		case GREEN: return gfx::hex(0x0c8a45);
		case BROWN: return gfx::hex(0x7d431f);
		case BLUE: return gfx::hex(0x1450c8);
		case PINK: return gfx::hex(0xf37fa8);
		case BLACK: return gfx::hex(0x17181c);
	}
}
