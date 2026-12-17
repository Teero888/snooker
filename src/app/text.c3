<*
 Every text of the program in English and German. The German terms are those of the official translation of the rules
 by the federations of Austria, Germany and Switzerland (ÖSBV, DBU, Swiss Snooker, August 2024), except that it is
 "der Frame" here.

 A pair must have the same placeholders in the same order; test/text_test.c3 checks that, and that the fonts have every
 character.
*>
module snooker::app;
import snooker::rules, snooker::gfx, std::os::env;

faultdef NO_SUCH_LANGUAGE;

enum Language : char (String code, String name)
{
	ENGLISH { "en", "English" },
	GERMAN  { "de", "Deutsch" },
}

Language language;

enum Text : char (String en, String de)
{
	// Main menu
	MAIN_MENU        { "Main menu", "Hauptmenü" },
	CONTINUE_MATCH   { "Continue match", "Match fortsetzen" },
	LAST_RESULT      { "Last result", "Letztes Ergebnis" },
	MATCH_LINE       { "%s – %s, frame %d", "%s – %s, Frame %d" },
	NEW_MATCH        { "New match", "Neues Match" },
	PLAYERS          { "Players", "Spieler" },
	STATISTICS       { "profiles and statistics", "Profile und Statistik" },
	FULL_SCREEN      { "Full screen", "Vollbild" },
	LEAVE_FULL       { "Leave full screen", "Vollbild verlassen" },
	CLOSE_PROGRAM    { "Close program", "Programm beenden" },

	// Setup
	PLAYER_1         { "Player 1", "Spieler 1" },
	PLAYER_2         { "Player 2", "Spieler 2" },
	CHOOSE_PLAYER    { "Choose player", "Spieler wählen" },
	BREAK_OFF        { "Break off", "Anstoß" },
	THE_BREAK_OFF    { "Break-off", "Anstoß" },
	BREAKS_OFF       { "breaks off", "macht den Anstoß" },
	DRAW_LOTS        { "Draw lots", "Auslosen" },
	WON_THE_DRAW     { "%s won the draw", "%s hat das Los gewonnen" },
	REDS             { "Reds", "Rote" },
	FRAMES           { "Frames", "Frames" },
	OPEN_END         { "Open end", "Open End" },
	OPEN_END_NOTE    { "no match winner", "ohne Matchsieg" },
	ONE_FRAME        { "One frame", "Ein Frame" },
	BEST_OF          { "Best of %d", "Best of %d" },
	FIRST_TO         { "first to %d", "%d zum Sieg" },
	START_MATCH      { "Start match", "Match starten" },
	ENDS_MATCH       { "Ends the match %s – %s;", "Beendet das Match %s – %s;" },
	ENDS_MATCH_2     { "its score stays in the statistics.", "der Stand bleibt in der Statistik." },

	// Players
	FIRST_PLAYER     { "First player", "Erster Spieler" },
	SECOND_PLAYER    { "Second player", "Zweiter Spieler" },
	NEW_PLAYER       { "New player", "Neuer Spieler" },
	GUEST            { "Guest", "Gast" },
	GUESTS           { "Guests", "Gäste" },
	WITHOUT_STATISTICS { "without statistics", "ohne Statistik" },
	NO_PLAYERS       { "No players yet. Who has a profile gets statistics.", "Noch keine Spieler. Wer ein Profil hat, bekommt eine Statistik." },
	RENAME           { "Rename", "Umbenennen" },
	DELETE_PLAYER    { "Delete %s?", "%s löschen?" },
	MATCHES_STAY     { "The matches are kept. The same name brings the profile back.", "Die Matches bleiben. Mit demselben Namen kommt das Profil zurück." },
	NAME_TAKEN       { "Another player has or had this name.", "Ein anderer Spieler heißt oder hieß schon so." },

	// Statistics
	NOTHING_PLAYED   { "Nothing played yet", "Noch nichts gespielt" },
	MATCHES_WON      { "matches won", "Matches gewonnen" },
	FRAMES_WON_LONG  { "frames won", "Frames gewonnen" },
	HIGHEST_BREAK    { "highest break", "höchstes Break" },
	POT_SUCCESS      { "of %d pots made", "von %d Pots gelungen" },
	BREAKS_FROM      { "breaks of %d or more", "Breaks ab %d" },
	POINTS_POTTED    { "points potted", "Punkte gelocht" },
	FOULS_GIVEN      { "fouls (%d points)", "Fouls (%d Punkte)" },
	TIME_PER_STROKE  { "per stroke", "pro Stoß" },
	TIME_PER_FRAME   { "per frame", "pro Frame" },
	POTTED           { "Balls potted", "Gelochte Bälle" },
	AGAINST          { "Against", "Gegen" },
	MATCHES          { "Matches", "Matches" },

	// Names
	NAME             { "Name", "Name" },
	SHIFT            { "Shift", "Umschalt" },
	SPACE            { "Space", "Leerzeichen" },
	DELETE           { "Delete", "Löschen" },
	CLEAR            { "Clear", "Leeren" },
	DONE             { "Done", "Fertig" },
	CANCEL           { "Cancel", "Abbrechen" },

	// The strip along the top
	FRAME_NO         { "Frame %d", "Frame %d" },
	STRIP_BEST_OF    { "best of %d", "Best of %d" },
	STRIP_ONE        { "single frame", "einzelner Frame" },
	STRIP_OPEN       { "open end", "Open End" },
	GAME_MENU        { "Game menu", "Spielmenü" },
	REDO             { "Redo", "Wiederholen" },
	CANNOT_SAVE      { "Saving does not work", "Speichern funktioniert nicht" },

	// Start of a frame
	TO_BREAK_OFF     { "%s to break off", "%s macht den Anstoß" },
	N_REDS           { "%d reds", "%d Rote" },
	ONE_RED          { "%d red", "%d Rote" },
	ONE_EACH         { "1 each", "je 1" },
	CUE_BALL         { "Cue ball", "Spielball" },
	IN_THE_D         { "in the D", "im D" },

	// Scoreboard
	FRAMES_WON       { "Frames", "Frames" },
	N_AHEAD          { "%d ahead", "%d vorn" },
	NEEDS_SNOOKER    { "needs %d snooker", "braucht %d Snooker" },
	NEEDS_SNOOKERS   { "needs %d snookers", "braucht %d Snooker" },
	BEST_BREAK       { "Best break", "Höchstes Break" },
	BEST_BREAK_N     { "Best break %d", "Höchstes Break %d" },
	BREAK            { "Break", "Break" },
	REMAINING        { "Remaining", "Noch möglich" },
	CLAIM_FRAME      { "Claim frame", "Frame beanspruchen" },
	POT_MISSED       { "Missed", "Verschossen" },
	SAFETY           { "Safety", "Safety" },
	END_OF_TURN      { "end of turn", "Aufnahme zu Ende" },
	FOUL             { "Foul", "Foul" },
	UNDO             { "Undo", "Rückgängig" },
	PLUS_ONE_RED     { "+1 red", "+1 Rote" },
	PLUS_ONE_NOTE    { "+1 red if two fell at once", "+1 Rote, wenn zwei gefallen sind" },

	// What is on
	IS_ON            { "%s is on", "Ball on: %s" },
	ANY_COLOUR_IS_ON { "Any colour is on", "Ball on: beliebige Farbe" },
	FREE_BALL_IS_ON  { "Free ball: any ball counts as %s", "Free Ball: jeder Ball zählt als %s" },
	ONE_MISS         { "%s. 1 miss so far", "%s. Bisher 1 Miss" },
	MISSES           { "%d misses in a row: the next can cost the frame", "%d Misses in Folge: das nächste kann den Frame kosten" },
	RESPOTTED_IS_ON  { "Re-spotted black: the next pot or foul decides", "Re-spotted Black: der nächste Pot oder ein Foul entscheidet" },

	// What undo takes back
	BALL_AND_POINTS  { "%s, %d", "%s, %d" },
	WAS_FOUL         { "Foul, %d", "Foul, %d" },
	WAS_PENALTY      { "Penalty, %d", "Strafe, %d" },
	WAS_CONCESSION   { "Concession", "Aufgabe" },
	WAS_CLAIM        { "Claim", "Frame beansprucht" },
	WAS_RERACK       { "Restart", "Neustart" },
	WAS_DRAW         { "First on the black", "Beginn auf Schwarz" },
	WAS_NEXT         { "Set-up of frame %d", "Aufbau Frame %d" },

	// Foul
	FOUL_VALUE       { "The value of the ball on or of the highest ball involved, at least 4.", "Wert des Ball on oder des höchsten beteiligten Balls, mindestens 4." },
	NO_COLOUR_NAMED  { "No colour named yet: 7.", "Noch keine Farbe angesagt: 7." },
	BY               { "By", "Von" },
	POINTS_FOR       { "Points for %s", "Punkte für %s" },
	THEN             { "Then", "Danach" },
	REDS_POCKETED    { "Reds pocketed in the foul", "Beim Foul gefallene Rote" },
	PLAYS_NEXT       { "plays next", "ist an der Reihe" },
	FREE_BALL        { "Free ball", "Free Ball" },
	FOR_PLAYER       { "for %s", "für %s" },
	PLAYS_AGAIN      { "plays again", "spielt noch einmal" },
	FOUL_AND_MISS    { "Foul and a miss", "Foul and a Miss" },
	BALLS_PUT_BACK   { "balls put back", "Bälle zurücklegen" },
	ONLY_INTENTIONAL { "only if intentional", "nur bei Absicht" },
	WHITE_ANYWHERE   { "white placed anywhere", "Weiß frei auf dem Tisch" },
	PUT_BALLS_BACK   { "Balls put back", "Bälle zurücklegen" },
	TOUCHED_BEFORE   { "touched before the stroke", "vor dem Stoß berührt" },
	MISS_NUMBER      { "Miss number %d", "%d. Miss" },
	FRAME_TO_PLAYER  { "frame to %s", "Frame an %s" },
	N_POINTS_TO      { "%d points to %s", "%d Punkte an %s" },
	STAYS            { "%s stays at the table.", "%s bleibt am Tisch." },
	ENDS_FRAME       { "With only the black left, a foul ends the frame,", "Mit nur noch Schwarz beendet ein Foul den Frame," },
	ENDS_FRAME_2     { "unless it levels the scores.", "außer es führt zum Gleichstand." },

	// Game menu
	BACK_TO_GAME     { "Back to the game", "Zurück zum Spiel" },
	CONCEDE_FRAME    { "Concede the frame", "Frame aufgeben" },
	RESTART_FRAME    { "Restart the frame", "Frame neu starten" },
	SPOT_BLACK       { "Spot the black again", "Schwarz neu spotten" },
	STALEMATE        { "stalemate, both players agree", "Pattsituation, beide sind einverstanden" },
	MATCH_IS_KEPT    { "the match is kept", "das Match bleibt gespeichert" },
	WHO_CONCEDES     { "Who concedes frame %d?", "Wer gibt Frame %d auf?" },
	WINS_THE_FRAME   { "%s wins the frame", "%s gewinnt den Frame" },
	CONCEDE_RULE     { "only once a player needs penalty points", "erst wenn jemand Strafpunkte braucht" },

	// End of a frame
	FRAME_TO         { "Frame to %s", "Frame geht an %s" },
	WINS_MATCH       { "%s wins the match", "%s gewinnt das Match" },
	SET_UP_FRAME     { "Set up frame %d", "Frame %d aufbauen" },
	X_BREAKS_OFF     { "%s breaks off", "%s macht den Anstoß" },
	DURATION         { "Duration %s", "Dauer %s" },
	PLAY_AGAIN       { "Play again", "Revanche" },
	FRAME            { "Frame", "Frame" },
	BY_BLACK         { "Decided on the black", "Auf Schwarz entschieden" },
	BY_RESPOT        { "Decided on the re-spotted black", "Mit der Re-spotted Black entschieden" },
	BY_CONCEDING     { "%s conceded", "%s hat aufgegeben" },
	BY_CLAIM         { "Claimed, more than seven ahead with only the black left", "Beansprucht: mehr als sieben vorn, nur noch Schwarz übrig" },
	BY_DISTANCE      { "%s is more than seven behind with only the black left", "%s liegt mehr als sieben zurück, nur noch Schwarz übrig" },
	BY_MISSES        { "%s missed again after a warning", "%s: erneutes Miss nach Verwarnung" },

	// Re-spotted black
	RESPOTTED        { "%d all. The black is re-spotted.", "Je %d Punkte: Re-spotted Black" },
	DRAW_FOR_START   { "Draw lots; the winner chooses who plays first.", "Bitte losen. Wer gewinnt, bestimmt, wer beginnt." },
	CHOOSES_START    { "%s won the draw and chooses who plays first.", "%s hat das Los gewonnen und bestimmt, wer beginnt." },
	PLAYS_FIRST      { "plays first", "beginnt" },

	// Keys
	KEY_BACKSPACE    { "Backspace", "Rücktaste" },
}

fn String tr(Text t) => language == GERMAN ? t.de : t.en;

<* A text with its placeholders filled in. In temp memory. *>
fn String say(Text t, args...) => string::tformat(tr(t), ...args);

<* The name of a ball as it stands alone. *>
fn String ball_name(Ball ball)
{
	if (language == ENGLISH) return ball.label;
	switch (ball)
	{
		case NONE: return "";
		case RED: return "Rot";
		case YELLOW: return "Gelb";
		case GREEN: return "Grün";
		case BROWN: return "Braun";
		case BLUE: return "Blau";
		case PINK: return "Pink";
		case BLACK: return "Schwarz";
	}
}

<* The name within a sentence: "counts as green", "zählt als Grün". *>
fn String ball_in_text(Ball ball) => language == ENGLISH ? ball.label.to_lower_tcopy() : ball_name(ball);

<* A duration for reading: "24 min", "1 h 05 min". *>
fn String time_text(long seconds)
{
	long minutes = max((seconds + 30) / 60, 1L);
	return minutes < 60 ? string::tformat("%d min", minutes) : string::tformat("%d h %02d min", minutes / 60, minutes % 60);
}

<* What is printed on a key. *>
fn String key_name(char key)
{
	switch (key)
	{
		case gfx::KEY_LEFT: return "←";
		case gfx::KEY_RIGHT: return "→";
		case gfx::KEY_UP: return "↑";
		case gfx::KEY_DOWN: return "↓";
		case gfx::KEY_F11: return "F11";
		case gfx::KEY_BACKSPACE: return tr(KEY_BACKSPACE);
		case gfx::KEY_TAB: return "Tab";
		case gfx::KEY_ENTER: return "Enter";
		case gfx::KEY_ESCAPE: return "Esc";
		case '-': return "−";
		default: return string::tformat("%c", key);
	}
}

<* The language of the system, for the first start. *>
fn Language system_language() => @pool()
{
	String[3] names = { "LC_ALL", "LC_MESSAGES", "LANG" };
	foreach (name : names)
	{
		String value = env::tget_var(name) ?? "";
		if (value.len) return value.starts_with("de") ? Language.GERMAN : Language.ENGLISH;
	}
	return ENGLISH;
}

fn Language? language_by_code(String code)
{
	foreach (l : Language::values) if (l.code == code) return l;
	return NO_SUCH_LANGUAGE~;
}
