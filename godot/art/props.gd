extends RefCounted
## Hand-painted pixel grids. All three objects share the same floor anchor
## and render directly at native board resolution, including their shadows.

const SIZE := 56
const FOOT := Vector2(28, 45)
const PALETTE := {
	"1": Color("#381d2b"), "2": Color("#572937"), "3": Color("#7c3833"),
	"4": Color("#9c4531"), "5": Color("#be6034"), "6": Color("#d57d41"),
	"7": Color("#ed9b4e"), "8": Color("#ffc47a"), "9": Color("#ffe3aa"),
	"#": Color("#120f22"), "_": Color("#0d0b21aa"), "~": Color("#0d0b2155"),
	"+": Color("#0d0b2133"), "g": Color("#f6aa39"), "y": Color("#ffdd66"),
	"w": Color("#fffae1"), "a": Color("#212339"), "b": Color("#33324e"),
	"c": Color("#434468"), "d": Color("#535b7e"), "e": Color("#707da1"),
	"f": Color("#8e9ab8"), "h": Color("#b6c6d8"), "i": Color("#eaeadf"),
	"j": Color("#1a3453"), "k": Color("#225476"), "l": Color("#1c7c98"),
	"m": Color("#1cbfc8"), "n": Color("#47f3e0"), "o": Color("#bafff4"),
	"p": Color("#10767e"),
}
const SPRITES := {
	"crate": [
		"...............#",
		".............##6##",
		"...........##99446##",
		".........##997788446##",
		".....####9944667788446####",
		"....#ii99778844667788446hh#",
		"....#hhi866778844667786hff#",
		"....#fwh988667788446668fae#",
		"....#eef699886677866885edd#",
		"....#66e266998866688551d44#",
		"....#66112266hh6ff55111144#",
		"....#66114428fafae61221144#",
		"....#66188886eeedd46666144#",
		"....#6686666666d4444444644#",
		"....#hh66666116241144444ff#",
		"..###fah111151624131111fae6####",
		".#ii9eef744451624132225edd776hh#",
		".#hhi##e577451624132553d##66hff#",
		".#fwh98##5577hh2ff5533##8668fae#",
		".#eef6998##55fafae33##666885edd#",
		".#66e266998##eeedd##86688551d44#",
		".#66142266998##d##6668855112144#",
		".#6614442266998#866885511222164#",
		".#661444512266hh6ff5511132299446##",
		".#661444514428fafae612213997788446##",
		".#661444514886eeedd46629944667788446####",
		".#66144888866666d44ii99778844667788446hh#",
		".#66188666666116241hhi866778844667786hff#",
		".#66866666611516241fwh988667788446668fae#",
		".#hh666111144516241eef699886677866885edd#",
		".#fah1145144451624166e266998866688551d44#",
		".#eef7445144451624166112266hh6ff55111144#",
		".###e5775144451624166184888fafae66626144#",
		".+####557744451624166868666eeedd44464644#+",
		".++_####55774516241hh66666666d44444444ff#+",
		"++~___####5577hh2fffah161111624111141fae#++",
		"++~_____####55fafaeeef714451624132215edd#++",
		"++~~______####eeedd##e577451624132553d###++",
		".++~~_______####d######5577hh2ff5533####++",
		".+++~~________#####__####55fafae33####~+++",
		"...++~~~________#______####eeedd####~~++",
		"....+++~~~~______________####d####~~+++",
		".......++++~~~~~_________~~#####++++",
		"..........+++++++~~~~~~~~~+++#+++",
		".................+++++++++",
	],
	"pillar": [
		"....................#",
		"..................##e##",
		"...............###iifee####",
		"............###hhiffeffeehh###",
		"...........#hhiiffeebeeffee#hh#",
		"..........#hhiffeebblbbeeffee##",
		"........##iiffeebblwwllbbeeffee##",
		"......##iiffeebbllooooollbbeeffee##",
		".....#iiffeebbllnnnnonnnnllbbeeffee#",
		".....#iiiiffeebbllnnnnnllbbeeffffff#",
		".....#ddibiiffeebbllnllbbeefffffbbb#",
		".....#dddbiiiiffeebblbbeeffffffbbbb#",
		".....###dbddiiiiffeebeeffffffbbbb###",
		"......####ddddibiiffeffffffbbbb####",
		".......#####dddbiiiiffffbbbbb#####",
		".......#ee####dbddiifffbbbb####cc#",
		".......###ee####ddddfbbbb####cc###",
		"........####ee####ddbbb####cc####",
		".........#fe##ee####b####cc##dd#",
		".........#feaa##ee#####cc##aadd#",
		".........#febbaa##ee#cc##aaaadd#",
		".........#febkbbaa##c##aaaajadd#",
		".........#febkkkbbae#daaajjjadd#",
		".........#febkkkkkbefdajjjjjadd#",
		".........#eebkookkbefdajjnnjadd#",
		".........#eebkmmokbefdajnmmjadd#",
		".........#eeookkmkbefdajmjjnndd#",
		".........#eemmkkkkbefdajjjjmmdd#",
		".........#eeboknkobefdanjnjnadd#",
		".........#eebmknkmoefdnmjnjmadd#",
		".........#eebkokkomefdmnjjnjadd#",
		".........#eebkmkombefdamnjmjadd#",
		".........#eebbkomkbeedajmnjaadd#",
		".........#eeffbmkkbeedajjmadddd#",
		"........##ddddffbbbeedaaaddbbcc##",
		"......##ee##ddddffbeedaddbbcc##cc##",
		".....#iieeee##ddddfeeddbbcc##ddddff#",
		".....#id##eeee##dddeedbcc##dddd##bf#",
		"....##ddkk##eeee##ddecc##dddd##kkbc##",
		"...#hhddddkd##eeee##c##dddd##bkbbccee#",
		"...#hh##ddddkk##eeee#dddd##kkbbcc##ff#",
		"...#cchh##ddddkd##eeddd##bkbbcc##ffbb#+",
		"...#ccccah##ddddkk##d##kkbbcc##afbbbb#++",
		".++#ccccachh##ddddki#fkbbcc##ffabbbbb#~+++",
		".++###ccacccah##ddddfcbcc##ffbbabbb###~~++",
		"++~_####acccachh##ddccc##ffbbbbab####_~~~++",
		"++~___####ccaccchh##c##fabbbbbb####___~~~++",
		"++~~____####accccchh#ffbabbbb####____~~~~++",
		".++~~_____####ccccccfbbbabb####_____~~~~++",
		".+++~~______####ccccbbbba####______~~~~+++",
		"...++~~~______####ccbbb####______~~~~~++",
		"....+++~~~~_____####b####_____~~~~~~+++",
		".......++++~~~~~__#####__~~~~~~~++++",
		"..........+++++++~~~#~~~~~+++++++",
		".................+++++++++",
	],
	"barrel": [
		".................#######",
		"............#####1111111#####",
		"..........##11111888888811111##",
		".........#118888833333338888811#",
		"........#18833334433333yyg333881#",
		".......#18833333364442ggggg233881#",
		".......#183344666666622ggg2263381#",
		".......#1886664444666222222246881#",
		"........#18999666644446222666881#",
		".......#3211888999966644488881122#",
		"......##3245111118888888111112222##",
		"......#c###5627871111111243322###a#",
		"......#cdie###7875255544243###aaaa#",
		"......#bdaeefh#############cibaaab#",
		"......##bbbefhiihfffeeieedccabbbb##",
		"......#2###bddiahfffeeaeedcddb###1#",
		"......#2324###ddddddddddddd###2221#",
		".....#123245yyyy11#########32222211#",
		".....#1232451gg18811554424332222211#",
		".....#1232451gg14881154424332222211#",
		".....#1232411gg14485154424332222211#",
		"......#23241yggg448515442433222221#",
		"......#23241gggg448515442433222221##",
		"......#23241y611488115442433222#997##",
		"......#232416611881155442433222#777##",
		"......#23241117111255544243322##ppp###",
		"......##3241117875255544243322#mmmm###",
		"....++#c###5627875255544243322##ppp###+",
		"...++_#cdie###7875255544243####pppp###++",
		".+++__#bdaeefh#############ci#popppj###+++",
		".++___##bbbefhiihfffeeieedcca#popppjj##~++",
		"++~____####bddiahfffeeaeedcdd#pppppjj##~~++",
		"++~_____#24###ddddddddddddd###j9998jj##~~++",
		"++~~____#11562#############32#j9998jj##~~++",
		".++~~____##111787525554424311#j8888jj##~++",
		".+++~~_____###1111111111111####jjjjj###+++",
		"...++~~~______#############__###jjj###++",
		"....+++~~~~___________________#######++",
		".......++++~~~~~_________~~~~~~~###+",
		"..........+++++++~~~~~~~~~+++++++",
		".................+++++++++",
	],
}
static var _sprites := {}
static var _icons := {}


static func _prepare(kind: String) -> void:
	if kind in _sprites or kind not in SPRITES:
		return
	var rows: Array = SPRITES[kind]
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var start := Vector2i(8, SIZE - rows.size())
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				image.set_pixel(start.x + x, start.y + y, PALETTE[row[x]])
	_sprites[kind] = ImageTexture.create_from_image(image)
	# Crop the empty sky above the shorter sprites in the toolbar.
	var side := maxi(42, rows.size())
	var region := AtlasTexture.new()
	region.atlas = _sprites[kind]
	region.region = Rect2(FOOT.x - (side >> 1), SIZE - side, side, side)
	region.filter_clip = true
	_icons[kind] = region


static func icon(kind: String) -> Texture2D:
	_prepare(kind)
	return _icons.get(kind)


static func draw(canvas: Control, pos: Vector2, kind: String, alpha := 1.0) -> void:
	_prepare(kind)
	if kind in _sprites:
		canvas.draw_texture(_sprites[kind], (pos - FOOT).round(), Color(1, 1, 1, alpha))
