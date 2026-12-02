## GhostBody — a friend's hero as the host's monsters see it (net.js ghosts): where they stand and whether
## they are down. Monsters chase and hit the nearest hero; a hit on a friend is sent to their game, which
## applies its own armour (dmp.js {hurt}). Never added to the scene tree.
class_name GhostBody
extends Player

var net: Net
var peer := 0


func hurt(d: float) -> void:
	if dead > 0.0:
		return
	net.send_hurt(peer, d)
