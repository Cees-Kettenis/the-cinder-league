extends RefCounted
## Player suggestions use their own random stream so rerolls cannot change a rival or bout.

# Each group pairs compatible stems and endings. Whole short names break up the rhythm.
const GIVEN := [
	["Al Ber Cad Dav El Fin Garr Kal Mav Ren Sor Tal Val Tor", "dan ric en an a in o is ia"],
	["Bran Dain Edr Finn Is Kest Mar Or Ron Tov Ves Wyl", "a en in ic an ia el yn"],
	["Ald Brev Cor Drav Em Har Jor Ker Luc Mel Os Sen Tav", "ian a is en us an ia o"],
	["Lys Cade Neve Rafe Ivo Orla Beck Nia Venn Kit Pell Hugh", ""],
]
const FAMILY := [
	["Ash Bell Bram Dun Fen Grey Hart Keld Mar Red Rook Thorn West Whit Wyn", "wick ley ford well ton field den by low"],
	["Cor El Gal Har Kel Lor Mar Nor Os Ren Sol Tal Val", "ven ren in ell en is an ey"],
	["Alder Black Bright Cairn Grey High Long North Red Stone", "fell burn wall brook well mere wood cliff dale"],
	["Voss Rill Hale Brand Quill Reed Harth Crow Slate Vey March Sorn", ""],
]

var _random := RandomNumberGenerator.new()
var _recent: Array[String] = []

func _pick(words: String) -> String:
	var options := words.split(" ")
	return options[_random.randi_range(0, options.size() - 1)]

func _part(groups: Array) -> String:
	var parts: Array = groups[_random.randi_range(0, groups.size() - 1)]
	var stem := _pick(parts[0])
	var ending := _pick(parts[1])
	if stem[-1] == ending.left(1):
		ending = ending.substr(1)
	return stem + ending

func roll() -> String:
	var given: String
	var family: String
	for attempt in 32:
		given = _part(GIVEN)
		family = _part(FAMILY)
		if given[0] != family[0] and given.right(2) != family.right(2) \
				and given.left(3) not in _recent and family.left(3) not in _recent:
			break
	_recent.append(given.left(3))
	_recent.append(family.left(3))
	if _recent.size() > 12:
		_recent.pop_front()
		_recent.pop_front()
	return given + " " + family
