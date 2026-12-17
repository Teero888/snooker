<* The players: choosing one for a match, and the page with all of them and their statistics. *>
module snooker::app;
import snooker::rules, snooker::gfx, snooker::match, snooker::store, snooker::stats;
import std::collections::list, std::math @norecurse;

const int CHOICES = 24;  // on the page to choose from: 4 columns
const int LIST_ROWS = 8; // on the page with the statistics
const int RIVALS = 3;

<* The statistics of one player as they are shown; worked out when the page is opened. *>
struct Sheet
{
	int player;
	Stats all;
	int rival_count;
	int[RIVALS] rivals;   // the opponents of the most frames
	Stats[RIVALS] against;
}

<* The profiles in alphabetical order, without the deleted ones. In temp memory. *>
fn int[] App.listed(&self)
{
	List{int} order;
	order.tinit();
	List{String} names;
	names.tinit();
	foreach (player, p : self.store.profiles)
	{
		if (p.deleted) continue;
		String name = p.name.to_lower_tcopy();
		sz at = names.len();
		while (at > 0 && compare(names[at - 1], name) > 0) at--;
		names.insert_at(at, name);
		order.insert_at(at, (int)player);
	}
	return order.array_view();
}

fn int compare(String a, String b) @private
{
	for (sz i = 0; i < min(a.len, b.len); i++) if (a[i] != b[i]) return (int)a[i] - (int)b[i];
	return (int)a.len - (int)b.len;
}

<* The buttons to turn the page of a list; only if it has more than one. *>
fn void App.pager(&self, float x, float y, float w, float h, int pages)
{
	self.page = math::clamp(self.page, 0, max(pages - 1, 0));
	if (pages < 2) return;
	if (self.ui.button(Id.PAGE_BACK, { x, y, w, h }, "←", 40, enabled: self.page > 0, key: gfx::KEY_LEFT)) self.page--;
	if (self.ui.button(Id.PAGE_ON, { x + w + 16, y, w, h }, "→", 40, enabled: self.page < pages - 1, key: gfx::KEY_RIGHT)) self.page++;
}

// ---------------------------------------------------------------------------------------------
// Choosing for a match

<* A player for the side that is being chosen for. Who was on the other side changes sides. *>
fn void App.choose(&self, int player)
{
	if (player != match::GUEST && self.players[1 - self.side] == player) self.players[1 - self.side] = self.players[self.side];
	self.players[self.side] = player;
	self.lots = -1;
	self.close_dialog();
}

fn void App.choose_page(&self)
{
	const float W = 444;
	const float H = 112;
	const float STEP_X = 460;
	const float STEP_Y = 128;
	const float Y = 944;
	Ui* ui = &self.ui;
	ui.bold(tr(self.side == 0 ? Text.FIRST_PLAYER : Text.SECOND_PLAYER), LEFT_X, 48, 44, TEXT);
	if (ui.button(Id.FORM_CLOSE, STRIP_BUTTON, tr(CANCEL), 32, key: gfx::KEY_ESCAPE))
	{
		self.close_dialog();
		return;
	}
	ui.draw.band(STRIP_H, 2, LINE_WEAK);
	int[] listed = self.listed();
	int first = self.page * CHOICES;
	int count = min((int)listed.len - first, CHOICES);
	for (int i = 0; i < count; i++)
	{
		int player = listed[first + i];
		Rect r = { LEFT_X + (float)(i % 4) * STEP_X, 136 + (float)(i / 4) * STEP_Y, W, H };
		char key = i < 9 ? (char)('1' + i) : 0;
		if (ui.option(Id.LISTED + i, r, self.store.profiles[player].name, 40, player == self.players[self.side], key))
		{
			self.choose(player);
			return;
		}
	}
	if (!listed.len) ui.medium(tr(NO_PLAYERS), gfx::PAGE_W / 2, 480, 40, TEXT_2, CENTRE, 1400);
	if (ui.button(Id.NEW_PLAYER, { LEFT_X, Y, W, 96 }, tr(NEW_PLAYER), 38, listed.len ? Kind.PLAIN : Kind.PRIMARY, key: listed.len ? 'N' : gfx::KEY_ENTER))
	{
		self.edit_name(self.side);
		return;
	}
	if (ui.button(Id.GUEST, { LEFT_X + STEP_X, Y, W, 96 }, tr(GUEST), 38, PLAIN, tr(WITHOUT_STATISTICS), 26, key: 'G'))
	{
		self.choose(match::GUEST);
		return;
	}
	self.pager(LEFT_X + 3 * STEP_X, Y, 214, 96, ((int)listed.len + CHOICES - 1) / CHOICES);
}

// ---------------------------------------------------------------------------------------------
// Statistics

fn void App.open_players(&self)
{
	self.show(PLAYERS);
	int player = self.sheet.player;
	if (player == match::GUEST || self.store.profiles[player].deleted) player = self.players[0];
	if (player == match::GUEST) player = self.players[1];
	self.select_player(player);
}

<* Shows a player, or the first one for GUEST. *>
fn void App.select_player(&self, int player)
{
	int[] listed = self.listed();
	if (player == match::GUEST && listed.len) player = listed[0];
	self.sheet = { .player = player };
	foreach (i, p : listed) if (p == player) self.page = (int)i / LIST_ROWS;
	if (player == match::GUEST) return;
	Sheet* s = &self.sheet;
	s.all = stats::of_player(&self.store, &self.match, player);
	for (int other = match::GUEST; other < (int)self.store.profiles.len(); other++)
	{
		if (other == player) continue;
		Stats against = stats::of_player(&self.store, &self.match, player, other);
		if (!against.frames) continue;
		int at = s.rival_count;
		while (at > 0 && s.against[at - 1].frames < against.frames) at--;
		if (at == RIVALS) continue;
		for (int i = min(s.rival_count, RIVALS - 1); i > at; i--)
		{
			s.rivals[i] = s.rivals[i - 1];
			s.against[i] = s.against[i - 1];
		}
		s.rivals[at] = other;
		s.against[at] = against;
		s.rival_count = min(s.rival_count + 1, RIVALS);
	}
}

fn void App.players_page(&self)
{
	const float LIST_W = 420;
	Ui* ui = &self.ui;
	self.page_strip(tr(PLAYERS));
	ui.draw.band(STRIP_H, 2, LINE_WEAK);
	bool free = self.dialog == NONE;
	int[] listed = self.listed();
	int pages = ((int)listed.len + LIST_ROWS - 1) / LIST_ROWS;
	int first = self.page * LIST_ROWS;
	int selected = -1;
	foreach (i, p : listed) if (p == self.sheet.player) selected = (int)i;
	// The arrows work also where the next player is on another page.
	for (int n = 0; n < listed.len; n++)
	{
		int row = n - first;
		bool shown = row >= 0 && row < LIST_ROWS;
		char key = n == selected - 1 ? gfx::KEY_UP : n == selected + 1 ? gfx::KEY_DOWN : 0;
		bool hit;
		if (shown)
		{
			Rect r = { LEFT_X, 120 + (float)row * 100, LIST_W, 88 };
			hit = ui.button(Id.LISTED + row, r, self.store.profiles[listed[n]].name, 36, n == selected ? Kind.CHOSEN : Kind.PLAIN, enabled: free || n == selected, key: free ? key : (char)0);
		}
		else if (free && key && ui.input.key == key)
		{
			ui.input.key = 0;
			hit = true;
		}
		if (hit && free)
		{
			self.select_player(listed[n]);
			return;
		}
	}
	bool more = pages > 1;
	Rect new = { LEFT_X, 944, more ? 244.0f : LIST_W, 96 };
	if (ui.button(Id.NEW_PLAYER, new, tr(NEW_PLAYER), 34, listed.len ? Kind.PLAIN : Kind.PRIMARY, enabled: free, key: listed.len ? 'N' : gfx::KEY_ENTER))
	{
		self.edit_name(-1);
		return;
	}
	if (free) self.pager(308, 944, 72, 96, pages);
	if (selected < 0)
	{
		ui.medium(tr(NO_PLAYERS), 520, 164, 40, TEXT_2, width: RIGHT_END - 520);
		return;
	}
	self.sheet_head();
	self.sheet_numbers();
}

<* The name, and what can be done with the profile. *>
fn void App.sheet_head(&self)
{
	const float X = 520;
	Ui* ui = &self.ui;
	int player = self.sheet.player;
	String name = self.store.profiles[player].name;
	Rect left = { 1384, 120, 240, 88 };
	Rect right = { 1640, 120, 232, 88 };
	if (self.dialog == DELETE)
	{
		ui.bold(say(DELETE_PLAYER, name), X, 144, 44, TEXT, width: 840);
		ui.medium(tr(MATCHES_STAY), X, 192, 30, TEXT_2, width: 840);
		if (ui.button(Id.DELETE_GO, left, tr(DELETE), 34, STOP, key: gfx::KEY_ENTER))
		{
			self.store.delete_player(player);
			self.save_players();
			foreach (&p : self.players) if (*p == player) *p = match::GUEST;
			self.close_dialog();
			self.select_player(match::GUEST);
			return;
		}
		if (ui.button(Id.FORM_CLOSE, right, tr(CANCEL), 34, key: gfx::KEY_ESCAPE)) self.close_dialog();
		return;
	}
	ui.bold(name, X, 164, 72, TEXT, width: 840);
	if (ui.button(Id.RENAME, left, tr(RENAME), 34, key: 'R'))
	{
		self.edit_name(-1, player);
		return;
	}
	if (ui.button(Id.DELETE, right, tr(DELETE), 34, key: 'D')) self.open_dialog(DELETE);
}

const float SHEET_X = 520;
const float SHEET_STEP = 346;

fn void App.sheet_number(&self, int column, float y, String number, String label)
{
	float x = SHEET_X + (float)column * SHEET_STEP;
	self.ui.bold(number, x, y, 56, TEXT, width: SHEET_STEP - 24);
	self.ui.medium(label, x, y + 48, 30, TEXT_2, width: SHEET_STEP - 24);
}

fn void App.sheet_numbers(&self)
{
	Ui* ui = &self.ui;
	Stats* s = &self.sheet.all;
	if (!s.strokes && !s.potted() && !s.frames)
	{
		ui.medium(tr(NOTHING_PLAYED), SHEET_X, 300, 40, TEXT_2);
		return;
	}
	float[3] y = { 276, 404, 532 };
	self.sheet_number(0, y[0], part_text(s.matches_won, s.matches), tr(MATCHES_WON));
	self.sheet_number(1, y[0], part_text(s.frames_won, s.frames), tr(FRAMES_WON_LONG));
	self.sheet_number(2, y[0], number_text(s.best_break), tr(HIGHEST_BREAK));
	int success = s.pot_success();
	self.sheet_number(3, y[0], success < 0 ? "–" : string::tformat("%d %%", success), say(POT_SUCCESS, s.potted() + s.missed));
	foreach (i, least : stats::BREAKS) self.sheet_number((int)i, y[1], number_text(s.breaks[i]), say(BREAKS_FROM, least));
	self.sheet_number(0, y[2], number_text(s.points), tr(POINTS_POTTED));
	self.sheet_number(1, y[2], number_text(s.fouls), say(FOULS_GIVEN, s.points_given));
	self.sheet_number(2, y[2], s.strokes ? string::tformat("%d s", s.stroke_time / s.strokes) : "–", tr(TIME_PER_STROKE));
	self.sheet_number(3, y[2], s.timed_frames ? time_text(s.frame_time / s.timed_frames) : "–", tr(TIME_PER_FRAME));

	// The balls potted, by colour
	ui.draw.rect({ SHEET_X, 620, RIGHT_END - SHEET_X, 180 }, CELL);
	ui.medium(tr(POTTED), SHEET_X + 24, 688, 34, TEXT_2, width: 210);
	ui.bold(number_text(s.potted()), SHEET_X + 24, 754, 44, TEXT);
	for (int v = 1; v <= 7; v++)
	{
		float x = 830 + (float)(v - 1) * 160;
		ui.ball(x, 688, 34, rules::ball_of(v));
		ui.bold(number_text(s.pots[v]), x, 758, 40, TEXT, CENTRE, 150);
	}

	// Against whom
	if (!self.sheet.rival_count) return;
	const float MATCHES_X = 1180;
	const float FRAMES_X = 1500;
	ui.medium(tr(AGAINST), SHEET_X, 852, 30, TEXT_2);
	ui.medium(tr(MATCHES), MATCHES_X, 852, 30, TEXT_2, RIGHT);
	ui.medium(tr(FRAMES), FRAMES_X, 852, 30, TEXT_2, RIGHT);
	ui.medium(tr(BEST_BREAK), RIGHT_END, 852, 30, TEXT_2, RIGHT);
	for (int i = 0; i < self.sheet.rival_count; i++)
	{
		Stats* a = &self.sheet.against[i];
		float row = 908 + (float)i * 56;
		int rival = self.sheet.rivals[i];
		ui.bold(rival == match::GUEST ? tr(GUESTS) : self.store.profiles[rival].name, SHEET_X, row, 38, TEXT, width: 480);
		ui.bold(versus_text(a.matches_won, a.matches), MATCHES_X, row, 38, TEXT, RIGHT);
		ui.bold(versus_text(a.frames_won, a.frames), FRAMES_X, row, 38, TEXT, RIGHT);
		ui.bold(number_text(a.best_break), RIGHT_END, row, 38, TEXT, RIGHT);
	}
}

fn String part_text(int won, int all) => string::tformat("%d / %d", won, all);
fn String versus_text(int won, int all) => string::tformat("%d – %d", won, all - won);

<* A number with its thousands apart. *>
fn String number_text(int n)
{
	if (n < 10_000) return string::tformat("%d", n);
	return string::tformat("%d %03d", n / 1000, n % 1000);
}
