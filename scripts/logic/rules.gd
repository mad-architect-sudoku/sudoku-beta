class_name Rules
extends RefCounted
## Чистые правила: конфликты, полнота, валидность, толщины границ регионов.

static func conflicts(g: Array, reg: Array, r: int, c: int) -> Array:
	var v: int = g[r][c]
	var out := []
	if v == 0:
		return out
	var n := g.size()
	for i in n:
		if i != c and g[r][i] == v:
			out.append([r, i])
		if i != r and g[i][c] == v:
			out.append([i, c])
	var id: int = reg[r][c]
	for rr in n:
		for cc in n:
			if (rr != r or cc != c) and reg[rr][cc] == id and g[rr][cc] == v:
				out.append([rr, cc])
	return out

static func is_complete(g: Array) -> bool:
	for row in g:
		for v in row:
			if v == 0:
				return false
	return true

static func is_valid(g: Array, reg: Array) -> bool:
	var n := g.size()
	for r in n:
		for c in n:
			if g[r][c] != 0 and conflicts(g, reg, r, c).size() > 0:
				return false
	return true

static func borders(reg: Array, r: int, c: int) -> Array:
	var n := reg.size()
	var id: int = reg[r][c]
	return [
		6 if c == 0 or reg[r][c - 1] != id else 2,
		6 if r == 0 or reg[r - 1][c] != id else 2,
		6 if c == n - 1 or reg[r][c + 1] != id else 2,
		6 if r == n - 1 or reg[r + 1][c] != id else 2,
	]
