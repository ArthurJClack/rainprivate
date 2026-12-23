extends Node
## Multiplayer session. A stub until package 0.9: always offline with one player, who is the host.
## Solo is a one-player session, so systems ask these questions from day one and never branch on "single player".

const LOCAL_PEER := 1


func is_host() -> bool:
	return true


func my_peer() -> int:
	return LOCAL_PEER


func player_count() -> int:
	return 1


func status() -> String:
	return "offline, 1 player"
