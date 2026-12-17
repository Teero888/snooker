<*
 The look: a painted scoreboard above, a desk to work at below.

 - Green is cloth: the player at the table, the winner, the chosen option. Nothing else is green.
 - The white ball marks what is current.
 - One light button per screen, the next normal step.
 - The balls are the only bright colours; the wood of the table is a dark one.
 What is only read has square edges; what can be clicked has slightly round ones and a darker lower edge. No gradients,
 shadows or frames.
*>
module snooker::app;
import snooker::gfx, snooker::rules;

const Color PAGE = gfx::hex(0x1a1c1d);
const Color FIELD = gfx::hex(0x26292a);        // the player not at the table; the shelf of balls
const Color CLOTH = gfx::hex(0x205a38);
const Color CLOTH_DARK = gfx::hex(0x17442a);
const Color CLOTH_SHADE = gfx::hex(0x1b4d30);
const Color CUSHION_EDGE = gfx::hex(0x2c6e48);
const Color CELL = gfx::hex(0x34383a);         // a ball that can be clicked
const Color CELL_HOVER = gfx::hex(0x454a4d);
const Color CELL_PRESSED = gfx::hex(0x2a2d2f);
const Color TEXT = gfx::hex(0xf2f0ea);
const Color TEXT_2 = gfx::hex(0xb4b8b6);
const Color TEXT_2_CLOTH = gfx::hex(0xc2d3c4);
const Color TEXT_LOST = gfx::hex(0x8c9291);    // the loser's points
const Color TEXT_OFF = gfx::hex(0x767c7c);
const Color SCORE_WAITING = gfx::hex(0xd2d3d0);
const Color WARNING = gfx::hex(0xf0a37e);
const Color WARNING_CLOTH = gfx::hex(0xf7c3a6);
const Color LINE = gfx::hex(0x4a5053);
const Color LINE_WEAK = gfx::hex(0x34383a);
const Color TABLE_LINE = gfx::hex(0x8fae97);
const Color POCKET = gfx::hex(0x0a0b0b);
const Color WOOD = gfx::hex(0x3d2b21);           // the frame of the table
const Color WOOD_DARK = gfx::hex(0x241a14);
const Color NUMERAL_OFF = gfx::hex(0x828685);

<* Kinds of buttons. *>
enum Kind : char (Color normal, Color hover, Color pressed, Color text, Color text_2)
{
	PLAIN    { gfx::hex(0x34383a), gfx::hex(0x454a4d), gfx::hex(0x2a2d2f), TEXT, TEXT_2 },
	ON_CLOTH { gfx::hex(0x17442a), gfx::hex(0x2c6e48), gfx::hex(0x12361f), TEXT, TEXT_2_CLOTH },
	CHOSEN   { gfx::hex(0x205a38), gfx::hex(0x2c6e48), gfx::hex(0x17442a), TEXT, TEXT_2_CLOTH },
	PRIMARY  { gfx::hex(0xe6e3da), gfx::hex(0xfbfaf6), gfx::hex(0xcbc8be), gfx::hex(0x17191a), gfx::hex(0x4c5152) },
	STOP     { gfx::hex(0x8c3a2c), gfx::hex(0xa54736), gfx::hex(0x722d22), TEXT, TEXT },
}

struct BallColors
{
	Color base;
	Color crescent;
	Color numeral;
}

// By the ball's value; 0 is the cue ball.
const BallColors[8] BALL_COLORS = {
	{ gfx::hex(0xf2efe6), gfx::hex(0xb3b1aa), gfx::hex(0x17191a) },
	{ gfx::hex(0xc8202c), gfx::hex(0x941821), gfx::hex(0xf7f5ef) },
	{ gfx::hex(0xf0bf1e), gfx::hex(0xb28d16), gfx::hex(0x17191a) },
	{ gfx::hex(0x12935a), gfx::hex(0x0d6d43), gfx::hex(0xf7f5ef) },
	{ gfx::hex(0x8a4f2a), gfx::hex(0x663a1f), gfx::hex(0xf7f5ef) },
	{ gfx::hex(0x2a62c4), gfx::hex(0x1f4991), gfx::hex(0xf7f5ef) },
	{ gfx::hex(0xee8fae), gfx::hex(0xb06a81), gfx::hex(0x17191a) },
	{ gfx::hex(0x17191a), gfx::hex(0x050606), gfx::hex(0xf7f5ef) },
};

// The columns everything is set to: a wide left block and a narrower right one.
const float LEFT_X = 48;
const float LEFT_END = 1140;
const float RIGHT_X = 1172;
const float RIGHT_END = 1872;
const float RIGHT_W = RIGHT_END - RIGHT_X;
const float HALF_X = 1530;       // second button of a pair in the right block
const float HALF_W = 342;
const float STRIP_H = 96;
const float DESK_Y = 616;        // where the board ends
const Rect STRIP_BUTTON = { 1640, 16, 232, 64 };
const float RADIUS = 6;
