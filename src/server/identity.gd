extends RefCounted
## What a player's own machine knows about who they are: a secret it made up once. Servers know them by it until Steam does
## that (docs/systems/server.md). user://identity.cfg; losing the file is losing the characters.

const PATH := "user://identity.cfg"


static func secret(path: String = PATH) -> String:
	var c := ConfigFile.new()
	c.load(path)
	var s := String(c.get_value("me", "secret", ""))
	if s.length() < 32:
		s = Crypto.new().generate_random_bytes(32).hex_encode()
		c.set_value("me", "secret", s)
		c.save(path)
	return s
