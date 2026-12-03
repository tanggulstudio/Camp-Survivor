## Leaderboard — the place where online boards (Steam, Google Play Games) plug in. For now it only remembers
## nothing and sends nothing: the game shows the player's own records (Daily.lines). To connect one later:
## - Steam: SteamLink would call Steam.findOrCreateLeaderboard(board, sort desc, display numeric), then
##   uploadLeaderboardScore(score) and downloadLeaderboardEntries for the top 10 / around me.
## - Google Play Games (Android): the Play Games Services v2 plugin's submitScore(board id, score) / loadTopScores.
## Both need a store account and IDs (STEAM.md lists the board name "daily_<date>").
class_name Leaderboard
extends RefCounted

const ONLINE := false


## Sends a score (stub: does nothing yet).
static func submit(board: String, score: int) -> void:
	if not ONLINE:
		return
	print("[board] would submit %s = %d" % [board, score])


## Top entries [{name, score}] (stub: always empty, so the panel shows "own records only").
static func top(_board: String, _n := 10) -> Array:
	return []
