extends RefCounted
## Orders from this machine: one line in, some lines out, then a dot by itself. Listens on 127.0.0.1 only; from elsewhere it
## takes an SSH tunnel. What the orders do is the server's business (src/server/server.gd order()).

const MOST := 400                  # bytes of a line

var order := Callable()            # (words: PackedStringArray) -> String
var _tcp := TCPServer.new()
var _on: Array = []                # [StreamPeerTCP, what came so far]


func open(port: int) -> int:
	return _tcp.listen(port, "127.0.0.1")


func close() -> void:
	for c: Array in _on:
		(c[0] as StreamPeerTCP).disconnect_from_host()
	_on.clear()
	_tcp.stop()


func poll() -> void:
	while _tcp.is_connection_available() and _on.size() < 4:
		_on.append([_tcp.take_connection(), ""])
	for i in range(_on.size() - 1, -1, -1):
		var c: StreamPeerTCP = _on[i][0]
		c.poll()
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_on.remove_at(i)
			continue
		var n := c.get_available_bytes()
		if n <= 0:
			continue
		var s := String(_on[i][1]) + (c.get_data(mini(n, MOST))[1] as PackedByteArray).get_string_from_utf8()
		while s.contains("\n"):
			var line := s.get_slice("\n", 0).strip_edges()
			s = s.substr(s.find("\n") + 1)
			if line != "":
				c.put_data((String(order.call(line.split(" ", false))) + "\n.\n").to_utf8_buffer())
		_on[i][1] = s.right(MOST)
