extends Control
## Guild street, drawn on a 2-pixel grid. All residents use their adventure sprites.
const Art = preload("res://art/sprites.gd")
var company := []
var tint := Color.WHITE
var t := 0.0

func _init():
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(520,274)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta):
	t += delta
	queue_redraw()

func _r(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))

func _roof(x: int,y: int,r: int,h: int,color: Color):
	for j in h:
		var w := roundi(r*pow(float(j+1)/h,1.35))
		_r(x-w-2,y+j,2*w+4,2,"#192136")
		_r(x-w,y+j,w,1,color.lightened(0.2 if j%4==0 else 0.0))
		_r(x,y+j,w,1,color.darkened(0.13 if j%4==0 else 0.29))
		if j%4==0: _r(x-w-1,y+j,2,1,"#ffb278")
	_r(x-r-2,y+h,2*r+4,3,"#151827")
	_r(x-r,y+h,2*r,1,"#976354")

func _house(x: int,y: int,r: int,roof: Color):
	_r(x-r,y,2*r,99-y,"#211e30")
	_r(x-r+2,y,2*r-4,96-y,"#79505a")
	_r(x-r+2,y+13,r-3,80-y,"#bb785f")
	for j in 2:
		var line := y+16+19*j
		_r(x-r+1,line-3,2*r-2,2,"#382234")
		for side in [-1,1]:
			var a: int = x+side*roundi(r*0.63)
			_r(a-5,line,10,13,"#402637")
			_r(a-3,line+1,6,10,"#ffad52")
			_r(a-3,line+1,6,3,"#ffe895")
			_r(a,line,1,12,"#603334")
			_r(a-4,line+6,8,1,"#603334")
			_r(a-5,line+12,10,1,"#d28a5f")
	_r(x-9,79,18,19,"#211a30")
	_r(x-7,81,14,16,"#573543")
	_r(x,81,1,16,"#2c2437")
	_r(x-3,89,1,2,"#ffba63")
	_r(x-12,97,24,2,"#a57468")
	_roof(x,y-15,r+5,26,roof)

func _draw():
	var unit := size/Vector2(260,137)
	draw_set_transform(Vector2.ZERO,0,unit)
	for j in 35:
		_r(0,j*2,260,2,Color("#273962").lerp(Color("#ffa880"),j/34.0))
	draw_circle(Vector2(86,34),18,Color("#ffdeaa25"))
	draw_circle(Vector2(86,34),13,Color("#ffe7ad"))
	for j in 37:
		var x := (j*127+6)%260
		var y := (j*19+3)%29
		_r(x,y,1,1,Color("#ffe6bb",0.55+0.45*sin(j+t)))
	for j in 2:
		for x in 130:
			var y := 45+14*j+roundi(8*cos(x*0.081+j)+4*sin(x*0.34)+2*sin(x*0.83))
			_r(2*x,y,2,90-y,["#665275","#393554"][j])
	for j in 17:
		var x := 16*j
		var y := 49+((17*j)%28)
		_r(x-7,y,16,39,"#322c4c")
		_roof(x,y-10,9,12,Color("#574064"))
		_r(x-3,y+7,2,4,"#ffb472")
	_r(0,94,260,43,"#302c43")
	for j in 10:
		for k in 24:
			var x := k*12-6*(j%2)
			var y := 95+j*5
			var c := Color("#6b5564").lerp(Color("#332f48"),j/11.0)
			_r(x,y,11,4,c.lightened(0.035*((j*7+k*13)%5)))
			_r(x,y,10,1,c.lightened(0.12))
	_house(10,40,30,Color("#9e4340"))
	_house(253,37,31,Color("#435578"))
	_house(145,36,32,Color("#325273"))
	_r(144,6,2,18,"#272137")
	for j in 16:
		_r(146+j,roundi(6+sin(j*0.36-t*2)),1,9-j%3,tint)
	_r(138,51,15,20,"#251f36")
	_r(139,52,13,17,tint.darkened(0.6))
	draw_texture_rect(Art.portrait("bell"),Rect2(137,53,17,17),false)
	for x in [46,107,184,216]:
		_r(x-1,74,3,27,"#211c2c")
		_r(x-4,74,9,11,"#211c2c")
		_r(x-2,76,5,7,"#ffcf6e")
		_r(x-1,77,3,5,"#ffffbc")
		draw_circle(Vector2(x,79),12+sin(x+t*3),Color("#ffbd591f"))
		draw_circle(Vector2(x,79),7,Color("#ffbc6325"))
	draw_set_transform(Vector2.ZERO,0,unit*0.5)
	Art.room(self,Vector2(148,188),"shop",t,0,0.95)
	Art.room(self,Vector2(402,194),"forge",t,0,0.86)
	for j in company.size():
		var p := Vector2(198+63*j,222+12*(j%2))
		draw_circle(p-Vector2(0,2),13,Color(tint,0.22))
		Art.hero(self,p,company[j].kind,t+j*0.27,"idle",0,1 if j==0 else -1,0.98)
	var dist := fposmod(58*t+52,640.0)
	Art.hero(self,Vector2(dist-60,260),"ranger",t,"run",0,1,0.84)
	Art.hero(self,Vector2(599-dist,254),"paladin",t,"run",0,-1,0.82)
