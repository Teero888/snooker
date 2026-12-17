<*
 Every text of the program in English and German. The German terms are those of the official translation of the rules
 by the federations of Austria, Germany and Switzerland (ÖSBV, DBU, Swiss Snooker, August 2024).

 A pair must have the same placeholders in the same order; test/text_test.c3 checks that, and that the fonts have every
 character.
*>
module snooker::app;
import snooker::rules, snooker::match, std::os::env;

enum Language : char (String code, String name)
{
	ENGLISH { "en", "English" },
	GERMAN  { "de", "Deutsch" },
}

Language language;

enum Text : char (String en, String de)
{
	// Setup
	NEW_MATCH        { "New match", "Neues Match" },
	PLAYER_1         { "Player 1", "Spieler 1" },
	PLAYER_2         { "Player 2", "Spieler 2" },
	CHANGE_NAME      { "Change name", "Name ändern" },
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
	BACK_TO_MATCH    { "Back to the match", "Zurück zum Match" },

	// Names
	FIRST_PLAYER     { "First player", "Erster Spieler" },
	SECOND_PLAYER    { "Second player", "Zweiter Spieler" },
	NAME             { "Name", "Name" },
	SHIFT            { "Shift", "Umschalt" },
	SPACE            { "Space", "Leerzeichen" },
	DELETE           { "Delete", "Löschen" },
	CLEAR            { "Clear", "Leeren" },
	DONE             { "Done", "Fertig" },
	CANCEL           { "Cancel", "Abbrechen" },
	CLOSE            { "Close", "Schließen" },

	// The strip along the top
	FRAME_NO         { "Frame %d", "Frame %d" },
	STRIP_BEST_OF    { "best of %d", "Best of %d" },
	STRIP_ONE        { "single frame", "einzelnes Frame" },
	STRIP_OPEN       { "open end", "Open End" },
	MENU             { "Menu", "Menü" },
	REDO             { "Redo", "Wiederholen" },
	CANNOT_SAVE      { "The match cannot be saved", "Das Match kann nicht gespeichert werden" },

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
	END_OF_TURN      { "End of turn", "Aufnahme beenden" },
	FOUL             { "Foul", "Foul" },
	UNDO             { "Undo", "Rückgängig" },
	PLUS_ONE_RED     { "+1 red", "+1 Rote" },
	PLUS_ONE_NOTE    { "+1 red if two fell at once", "+1 Rote, wenn zwei gefallen sind" },

	// What is on
	IS_ON            { "%s is on", "Ball on: %s" },
	ANY_COLOUR_IS_ON { "Any colour is on", "Ball on: beliebige Farbe" },
	FREE_BALL_IS_ON  { "Free ball: any ball counts as %s", "Free Ball: jeder Ball zählt als %s" },
	ONE_MISS         { "%s. 1 miss so far", "%s. Bisher 1 Miss" },
	MISSES           { "%d misses in a row: the next can cost the frame", "%d Misses in Folge: das nächste kann das Frame kosten" },
	RESPOTTED_IS_ON  { "Re-spotted black: the next pot or foul decides", "Re-spotted Black: der nächste Pot oder ein Foul entscheidet" },

	// What undo takes back
	BALL_AND_POINTS  { "%s, %d", "%s, %d" },
	WAS_END_OF_TURN  { "End of turn", "Aufnahme beendet" },
	WAS_FOUL         { "Foul, %d", "Foul, %d" },
	WAS_PENALTY      { "Penalty, %d", "Strafe, %d" },
	WAS_CONCESSION   { "Concession", "Aufgabe" },
	WAS_CLAIM        { "Claim", "Frame beansprucht" },
	WAS_RERACK       { "Restart", "Neustart" },
	WAS_DRAW         { "First on the black", "Beginn auf Schwarz" },
	WAS_NEXT         { "Set-up of frame %d", "Aufbau Frame %d" },

	// Foul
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
	FRAME_AWARDED    { "Miss number %d: frame to %s", "%d. Miss: Frame an %s" },
	N_POINTS_TO      { "%d points to %s", "%d Punkte an %s" },
	STAYS            { "%s stays at the table.", "%s bleibt am Tisch." },
	ENDS_FRAME       { "With only the black left, a foul ends the frame,", "Mit nur noch Schwarz beendet ein Foul das Frame," },
	ENDS_FRAME_2     { "unless it levels the scores.", "außer es führt zum Gleichstand." },

	// Menu
	CONCEDE_FRAME    { "Concede the frame", "Frame aufgeben" },
	RESTART_FRAME    { "Restart the frame", "Frame neu starten" },
	SPOT_BLACK       { "Spot the black again", "Schwarz neu spotten" },
	STALEMATE        { "stalemate", "Pattsituation" },
	FULL_SCREEN      { "Full screen", "Vollbild" },
	LEAVE_FULL       { "Leave full screen", "Vollbild verlassen" },
	CLOSE_PROGRAM    { "Close the scoreboard", "Anzeige beenden" },
	MATCH_IS_KEPT    { "the match is kept", "das Match bleibt gespeichert" },
	WHO_CONCEDES     { "Who concedes frame %d?", "Wer gibt Frame %d auf?" },
	WINS_THE_FRAME   { "%s wins the frame", "%s gewinnt das Frame" },
	CONCEDE_RULE     { "By the rules, a frame is only conceded once a player needs penalty points.",
	                   "Laut Regeln wird ein Frame erst aufgegeben, wenn ein Spieler Strafpunkte braucht." },

	// End of a frame
	FRAME_TO         { "Frame to %s", "Frame geht an %s" },
	WINS_MATCH       { "%s wins the match", "%s gewinnt das Match" },
	SET_UP_FRAME     { "Set up frame %d", "Frame %d aufbauen" },
	X_BREAKS_OFF     { "%s breaks off", "%s macht den Anstoß" },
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
	return match::BAD_FILE~;
}
