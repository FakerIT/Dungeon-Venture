extends SceneTree
## A camera and staging study. The rehearsal doesn't call the game loop.
const UI = preload("res://ui.gd")
const AtlasData = preload("res://art/atlas.gd")
const Sprites = preload("res://art/sprites.gd")


func _initialize() -> void:
	call_deferred("start")


func start() -> void:
	root.title = "勇闯地下城  ·  小队与镜头演示"
	var board := Stage.new()
	board.theme = UI.skin()
	root.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.setup()
	var args := OS.get_cmdline_user_args()
	var folder: String = get_script().resource_path.get_base_dir()
	if "--shots" in args or "--test" in args:
		board.set_process(false)
		await process_frame
		var samples := [["panorama",-1,4.46],["cover",0,4.46],["cross",1,9.12],["gate",2,4.9]]
		for frame in samples:
			board.frame(frame[1],frame[2])
			await process_frame
			if "--shots" in args:
				await RenderingServer.frame_post_draw
				var err := root.get_texture().get_image().save_png(folder.path_join(frame[0]+".png"))
				assert(err==OK)
		board.test_controls()
		if "--test" in args:
			for n in 288:
				board.showreel(n / 12.0)
				await process_frame
		quit()
	elif "--film" in args:
		board.set_process(false)
		board.screening = true
		for n in 24 * 30:
			board.showreel(n / 30.0)
			await process_frame
		quit()
	elif "--probe" in args:
		var img: Image = AtlasData.SHEETS.heroes[0].get_image()
		for role in AtlasData.HEROES:
			var bounds := []
			for pose in ["idle","run","block","loot"]:
				var frame: int = (AtlasData.HEROES.find(role) * AtlasData.POSES.size() + AtlasData.POSES.find(pose)) * 16 + 8
				var rect := Sprites._region(AtlasData.SHEETS.heroes, frame)
				bounds.append(img.get_region(Rect2i(rect)).get_used_rect())
			print(role,"  ", bounds)
		for idx in board._used:
			print(idx,"  ",board._rooms[idx],"  ",board._points[idx].round(),"  ", board._day.map[idx].half)
		print("Full ",board._default_frame)
		quit()


class Stage extends "res://board.gd":
	const SQUAD := [7,16,4]
	const NAMES := ["苍盾队","赤羽队","金狮队"]
	const TINT := [Color("#69e3ff"), Color("#ff927c"), Color("#ffdb78")]
	const ROOM_NAME := ["双弩宝库", "地刺长廊", "双板圣坛"]
	const STEPS := [0.86,1.0,1.14]
	const DESIGN := Vector2(1440,900)
	const GROUND := Color("#08101e")
	const PAPER := Color("#fff5db")
	const SLATE := Color("#c3d1e2")
	const WAIT := 12.0
	var team := -1
	var factor := 1
	var paused := false
	var screening := false
	var tick := 3.65
	var zoom_level := 0.0
	var center := Vector2.ZERO
	var from_center := Vector2.ZERO
	var to_center := Vector2.ZERO
	var old_zoom := 0.0
	var to_zoom := 0.0
	var blend := 1.0
	var hover := -1
	var hits := {}
	var captions := []
	var edge_fade: GradientTexture2D
	var ratio := 1.0
	var canvas_origin := Vector2.ZERO
	var sizing := 1.0

	func setup():
		seed(2514)
		var state := G.fresh()
		G.empty(state)
		state.round = 6
		state.levels.merge({"chest":8, "trap":8, "shrine":8, "spring":2, "forge":3, "shop":3},true)
		for k in G.TYPES:
			state.stock[k] = 20
		var places := {1:"forge",2:"slime",3:"spring",4:"shrine",6:"bat",7:"chest",8:"wolf",10:"shop",11:"imp",12:"spring",13:"shop",16:"trap",17:"forge",18:"slime"}
		for i in places:
			G.place(state, i, places[i])
		for path in [[5,6,7,8,9],[6,1,2,3,4,9],[5,10,11,16,17,18,13,8],[11,12,13],[7,12],[2,7]]:
			for j in range(1,path.size()):
				G.road(state,path[j-1],path[j])
		configure(state, G.Day.new(state), {"mode":"play", "tool":"look", "hover":-1, "zoom":1.0, "pan":Vector2.ZERO, "follow":-1})
		edge_fade = GradientTexture2D.new()
		edge_fade.width = 512
		edge_fade.height = 320
		edge_fade.fill = GradientTexture2D.FILL_RADIAL
		edge_fade.fill_from = Vector2(0.50,0.50)
		edge_fade.fill_to = Vector2(1.21,0.50)
		edge_fade.gradient = Gradient.new()
		edge_fade.gradient.offsets = PackedFloat32Array([0.0,0.44,0.71,1.0])
		edge_fade.gradient.colors = PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT, Color("#0409193a"), Color("#020616bb")])
		frame(-1,tick)

	func target(i: int) -> Vector2:
		if i < 0:
			return _default_frame.get_center() + Vector2(-1,0)
		return _points[SQUAD[i]] - Vector2(0,14)

	func frame(i: int, sec: float):
		tick = sec
		team = i
		zoom_level = 0.0 if team < 0 else 1.0
		center = target(i)
		blend = 1.0
		render(tick)

	func focus_team(i: int, zoom := 1.0):
		team = i
		blend = 0.0
		from_center = center
		old_zoom = zoom_level
		to_zoom = 0.0 if i < 0 else zoom
		to_center = target(i)

	func showreel(sec: float):
		# A single continuous view, with three synchronized, staged vignettes.
		tick = sec
		var keys := [[0.0,-1],[1.94,-1],[3.38,0],[7.4,0],[8.81,1],[12.5,1],[14.74,2],[19.5,2],[21.7,-1],[24.0,-1]]
		for n in range(1,keys.size()):
			if sec > keys[n][0]:
				continue
			var a: int = keys[n-1][1]
			var b: int = keys[n][1]
			var p := smoothstep(keys[n-1][0],keys[n][0],sec)
			team = b if p > 0.5 else a
			center = target(a).lerp(target(b),p)
			zoom_level = lerpf(float(a >= 0),float(b >= 0),p)
			if a >= 0 and b >= 0 and a != b:
				zoom_level -= 0.87 * pow(sin(PI*p),2)
			break
		render(sec)

	func _process(dt: float) -> void:
		if not paused:
			tick += minf(dt,0.055)
		if blend < 1:
			blend = minf(1,blend + dt / 0.82)
			var f := smoothstep(0,1,blend)
			center = from_center.lerp(to_center, f)
			zoom_level = lerpf(old_zoom,to_zoom,f)
			if old_zoom > 0.7 and to_zoom > 0.7 and from_center.distance_to(to_center)>400:
				zoom_level -= 0.76 * pow(sin(PI*f),2)
		render(tick)

	func _input(event: InputEvent):
		if screening:
			return
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_0,KEY_ESCAPE,KEY_HOME: focus_team(-1)
				KEY_1,KEY_2,KEY_3: focus_team(event.keycode-KEY_1)
				KEY_TAB: focus_team((team+1)%3)
				KEY_SPACE: paused = not paused
				KEY_MINUS,KEY_KP_SUBTRACT: factor = maxi(0,factor-1)
				KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: factor = mini(2,factor+1)
				KEY_R: tick = [2.4,7.4,1.5][maxi(0,team)]
		if event is InputEventMouseMotion or event is InputEventMouseButton:
			var pointer: Vector2 = event.position
			var pos := (pointer - canvas_origin) / ratio
			hover = -1
			for action in hits:
				if hits[action].has_point(pos):
					hover = action
					break
			if hover < 0 and zoom_level < 0.73:
				var world := (pointer - _origin) / _scale
				for i in 3:
					var off: Vector2 = (world - _points[SQUAD[i]]).abs()
					if off.x + 2*off.y < 238:
						hover = i + 1
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover >= 0 else Control.CURSOR_ARROW
			if not event is InputEventMouseButton or not event.pressed:
				return
			match event.button_index:
				MOUSE_BUTTON_RIGHT: focus_team(-1)
				MOUSE_BUTTON_LEFT:
					match hover:
						0,1,2,3: focus_team(hover-1)
						4: paused = not paused
						5: factor = maxi(0,factor-1)
						6: factor = mini(2,factor+1)
						7: factor = 1
				MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
					var base := zoom_level if blend >= 1 else to_zoom
					var step := 0.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.25
					var next := clampf(base+step,0.0,1.25)
					if next < 0.01:
						focus_team(-1)
						return
					var selected := team
					if selected < 0 or (hover > 0 and hover <= 3):
						var nearest := INF
						for i in 3:
							var d := (pointer - (_origin + target(i)*_scale)).length()
							if d < nearest:
								nearest = d
								selected = i
						if hover > 0 and hover <= 3:
							selected = hover-1
					focus_team(selected,next)

	func test_controls():
		frame(-1,4.46)
		for key in [KEY_1,KEY_SPACE,KEY_EQUAL,KEY_MINUS,KEY_2,KEY_3,KEY_0]:
			var press := InputEventKey.new()
			press.keycode = key
			press.pressed = true
			_input(press)
			for i in 60:
				_process(1.0/60)
			if key in [KEY_1,KEY_2,KEY_3]:
				assert(team == key - KEY_1 and center.is_equal_approx(target(team)))
			if key == KEY_EQUAL:
				assert(factor == 2)
		assert(team == -1 and paused and factor == 1)
		_draw_test_camera()
		var mouse := InputEventMouseButton.new()
		mouse.position = _origin+_points[SQUAD[1]]*_scale
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = true
		_input(mouse)
		assert(team==1)
		for i in 60: _process(1.0/60)
		mouse.button_index = MOUSE_BUTTON_WHEEL_DOWN
		_input(mouse)
		assert(team==1 and to_zoom==0.75)
		mouse.button_index = MOUSE_BUTTON_RIGHT
		_input(mouse)
		assert(team==-1)
		paused = false
		print("Camera controls OK")

	func _draw_test_camera():
		hits.clear()
		_scale = ratio * 0.778
		_origin = (size*0.5 - target(-1) * _scale).round()

	func _draw():
		if not _day or size.x <= 0:
			return
		ratio = minf(size.x / DESIGN.x, size.y / DESIGN.y)
		canvas_origin = (size - DESIGN*ratio)*0.5
		_scale = ratio * 0.778 * pow(3.48,zoom_level)
		_origin = (size*0.5 - center * _scale).round()
		sizing = STEPS[factor]
		hits.clear()
		captions.clear()
		_world()
		_draw_lake()
		_draw_masonry()
		for i in _used:
			if i in SQUAD:
				continue
			_draw_room(i)
			for m in _day.map[i].mobs:
				var spot := _points[i] + Vector2(sin(tick*0.9 + i*3.3)*16,cos(tick*1.2 + i)*6)
				_shadow(spot,17)
				Art.foe(self,spot,m.kind,tick+i,"idle",0.0,0.83,1.0,i%2 == 1)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(Vector2.ZERO,size),Color("#020919",lerpf(0.15,0.07,zoom_level)))
		_world()
		var cycles := fposmod(tick,WAIT)
		_vault(_points[7],cycles)
		_spikes(_points[16],fposmod(cycles+6.0,WAIT))
		_temple(_points[4],cycles)
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(edge_fade, Rect2(Vector2.ZERO, size),false)
		draw_set_transform(canvas_origin,0,Vector2.ONE*ratio)
		_overlay()

	func _walking(t: float, begin: float, end: float) -> float:
		# Carry full stride speed through the middle of each walk.
		var f := clampf(inverse_lerp(begin,end,t),0,1)
		return lerpf(f,smoothstep(0,1,f),0.25)

	func _hero(i: int, pos: Vector2, job: String, face: int, pose := "idle", progress := 0.0, action := "") -> float:
		var k: float = sizing * {"knight":0.71,"rogue":0.69,"mage":0.65,"ranger":0.63,"berserker":0.69,"paladin":0.71}[job]
		var tint: Color = TINT[i]
		_light(pos,26*sizing,Color(tint,0.22),0.44)
		_shadow(pos,15*sizing)
		_ellipse(pos,Vector2(13,5)*sizing,Color(tint,0.92),maxf(1.0,1.6/_scale))
		var clock := tick+Atlas.HEROES.find(job)*0.16
		var distant := 1.0 - smoothstep(0.07,0.57,zoom_level)
		if distant>0.01:
			# Trace the silhouette without scaling the feet or moving contact points.
			var sheet: Array = Atlas.SHEETS.heroes
			var rect := Rect2((pos - sheet[2]*k).round(),sheet[1]*k)
			if face<0: rect.size.x *= -1
			var index := Art._step(progress)
			if pose=="run": index = Art._cycle(clock,TAU/19.0)
			if pose in ["idle","block"]: index = Art._cycle(clock,1.56)
			var src := Art._region(sheet,(Atlas.HEROES.find(job)*Atlas.POSES.size()+Atlas.POSES.find(pose))*16+index)
			var c := Color(tint.r*11,tint.g*11,tint.b*11,0.90*distant)
			draw_set_transform(_origin+rect.position*_scale)
			for dir in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN]:
				draw_texture_rect_region(sheet[0],Rect2(dir,rect.size*_scale),src,c)
			_world()
		Art.hero(self,pos,job,clock,pose,progress,face,k)
		if action:
			captions.append([pos,action,i])
		return k

	func _gleam(at: Vector2, color: Color, elapsed: float, amount := 12):
		if elapsed<0 or elapsed>=0.43:
			return
		var p := elapsed/0.43
		_light(at,33*(1-p),Color(color,1-p))
		for j in amount:
			var ray := Vector2.from_angle(j*2.39) * (8 + 19*fposmod(0.605*j,1.0))
			var head := at + ray*(0.2+p) + Vector2(0,10*p*p)
			draw_line(head,head-ray*0.31*(1.0-p),Color(color.lerp(Color.WHITE,j%2),1-p),1.7)
		draw_circle(at,3.5*(1-p),Color("#fff7be"))

	func _bolt(a: Vector2, b: Vector2, elapsed: float, duration: float):
		if elapsed >= 0 and elapsed < duration:
			var tip := a.lerp(b,elapsed/duration)
			var axis := (b-a).normalized()
			_light(tip,13,Color("#ffb3309f"))
			draw_line(tip-axis*43,tip-axis*10,Color("#ffa13890"),1.6)
			WireArt.arrow(self,tip+WireArt.HEIGHT,axis)
		_gleam(b,Color("#ffbd4d"),elapsed-duration)

	func _block(feet: Vector2, strength: float, hit: float):
		if strength <= 0.01: return
		var p := feet-Vector2(17,17)*sizing
		var impact := clampf(1.0-hit/0.35,0,1) if hit>0 else 0.0
		_light(p,27,Color("#58dcff",strength*(0.39+impact*0.6)))
		var poly := PackedVector2Array()
		for vertex in [Vector2(-11,-9),Vector2(-1,-15),Vector2(10,-11),Vector2(9,4),Vector2(5,11),Vector2(-2,16),Vector2(-9,8)]:
			poly.append(p + vertex*sizing*strength)
		draw_colored_polygon(poly,Color("#16497a"))
		poly.append(poly[0])
		draw_polyline(poly,GROUND,5.0)
		draw_polyline(poly,Color("#abedff"),2.2)
		draw_line(p-Vector2(1,10)*sizing,p-Vector2(1,-11)*sizing,Color("#54b9e5"),1.6)
		var gem := PackedVector2Array([p+Vector2(-1,-7),p+Vector2(4,-1),p+Vector2(-1,6),p+Vector2(-6,-1)])
		draw_colored_polygon(gem,AMBER)
		draw_line(p-Vector2(1,4),p+Vector2(-1,2),Color("#fffac1"),2)
		if strength<0.5: return
		var field := PackedVector2Array()
		for n in 19:
			var a := (n-9.0)/9
			field.append(p+Vector2(-14 + 8*a*a - impact*2,a*23)*sizing)
		draw_polyline(field,Color("#65d9ff",0.7*strength),2.2)
		draw_polyline(field,Color("#eeffff",strength),0.9)

	func _vault(o: Vector2,t: float):
		var left := o+Vector2(-142,12)
		var right := o+Vector2(137,-9)
		var pad := o+Vector2(-52,-25)
		var rogue := o+Vector2(103,-10)
		var start := o+Vector2(-5,-50)
		var step := _walking(t,0.7,2.95) - _walking(t,8.9,11.45)
		var thief := start.lerp(rogue,step)
		var ready := smoothstep(2.42,2.9,t) - smoothstep(7.41,7.92,t)
		var working := t>=3.0 and t<6.76
		var complete := t>=6.76 and t<11.9
		var elapsed := fposmod(t-3.08,1.12) if t>3.08 and t<6.41 else -1.0
		var impact := elapsed-0.54
		var kick := sin(PI*clampf(impact/0.29,0,1))*3.5
		var stand := _walking(t,1.37,2.9)-_walking(t,9.4,11.6)
		var guard := o+Vector2(-54,29).lerp(Vector2(23+kick,-3),stand)
		var cast := sin(t*2.4)*0.5+0.5
		var wizard := o+Vector2(37,53).lerp(Vector2(-22,53),stand)
		_light(pad,46,Color("#ffb64055"),0.6)
		Traps.Plates.draw(self,pad,"plate",0,0.76,t,0,1)
		Art.room(self,o+Vector2(6,-82),"chest",t,0.0,0.84)
		Wall.draw(self,left+Vector2(-27,-13.5),left+Vector2(31,15.5))
		Wall.draw(self,right-Vector2(31,15.5),right+Vector2(27,13.5))
		WireArt.bow(self,left,rogue,maxf(0.0,1-elapsed*2.8) if elapsed>=0 else 0.0)
		if complete:
			WireArt.disabled_bow(self,right)
			_gleam(right-WireArt.HEIGHT,MINT,t-6.76)
		else:
			WireArt.bow(self,right,pad)
		var m := wizard + Vector2(-28,-23)*sizing
		if ready > 0:
			var chain := PackedVector2Array()
			for j in 20:
				var p := j/19.0
				var point := m.lerp(guard+Vector2(1,-13),p)
				point.y -= sin(PI*p)*(12+1.7*sin(p*10+tick*4))
				chain.append(point)
				if posmod(floori(t*25)-j,6) == 0:
					draw_circle(point,1.65,Color("#a9ffff",ready))
			draw_polyline(chain,Color("#67eeff",ready*0.42),1.2)
		var progress := clampf((t-3.0)/3.76,0,1)
		var pose := "loot" if working else ("run" if step>0 and step<1 else "idle")
		var k := _hero(0,thief,"rogue",-1 if t>8.9 else 1,pose,progress,"拆除弩机" if working else ("已拆除" if complete and t<8.9 else ""))
		if working:
			Traps.pick(self,{"pose_p":progress,"facing":1},thief,right-WireArt.HEIGHT,k)
		_hero(0,guard,"knight",-1 if stand>0.94 or t>9 else 1,"block" if ready>0.3 else ("run" if stand>0 and stand<1 else "idle"),0,"举盾" if ready>0.5 else "")
		_block(guard,ready,impact)
		if elapsed >= 0:
			_bolt(left-WireArt.HEIGHT+Vector2(16,-1),o+Vector2(23,-3)-Vector2(31,17)*sizing,elapsed,0.54)
		_hero(0,wizard,"mage",-1 if t<9 else 1,"attack" if ready>0 else ("run" if stand>0 and stand<1 else "idle"),0.37+cast*0.2,"加固护盾" if ready>0.5 else "")
		if ready>0:
			_light(m,17+cast*7,Color("#41cafa",0.74*ready))
			draw_circle(m,3,Color("#e4ffff",ready))
			for j in 8:
				var a := tick*1.4+j*PI*0.25
				draw_circle(m+Vector2.from_angle(a)*10,1.1,Color("#8cefff",ready))

	func _spikes(o: Vector2,t: float):
		var button := o+Vector2(94,-35)
		var ambush := o+Vector2(-41,-39)
		var ranger := ambush+Vector2(-32,14)*(1-_walking(t,0.42,2.5)+_walking(t,10.08,11.81))
		var pressed := smoothstep(3.63,3.8,t)-smoothstep(11.45,11.85,t)
		var switch_pos := button-Vector2(0,18)
		Wall.draw(self,button-Vector2(28,14),button+Vector2(26,13))
		var color := Color("#fb604c").lerp(MINT,pressed)
		_light(switch_pos,29,Color(color,0.7))
		for j in 5:
			draw_circle(switch_pos,16-3.2*j,[INK,AMBER,INK,color,PAPER][j])
		var travel := clampf((t-3.63)*2.4,0,1)
		if pressed>0:
			var path := PackedVector2Array([button,button+Vector2(-67,33.5),o+Vector2(8,8)])
			draw_polyline(path,Color(MINT,pressed*0.85),1.8)
			draw_circle(button.lerp(path[2],travel),3,Color(MINT,pressed))
		for y in 3:
			for x in 2:
				var site := o+Vector2(4,21)+_project(x*27-13,y*27-27)
				if pressed > 0.84:
					Traps.plate(self,site,{"effect":"spike","disarmed":true},0.69,t)
				else:
					_light(site,28,Color("#ff52306f"),0.6)
					Traps.Plates.draw(self,site,"spike",0,0.72,t,0.5+sin(6*t+x+y)*0.18,1)
		var aim := clampf((t-2.6)/0.97,0,1)
		var pose := "attack" if aim>0 and aim<1 else ("run" if ranger!=ambush and t>0.42 and t<11.81 else "idle")
		_hero(1,ranger,"ranger",-1 if t>10.08 else 1,pose,aim,"射击开关" if t>2.25 and t<3.82 else ("掩护" if pressed else ""))
		_bolt(ambush+Vector2(25,-10),switch_pos,t-3.0,0.63)
		var a := _walking(t,3.93,5.96)-_walking(t,8.45,10.65)
		var b := _walking(t,4.36,6.47)-_walking(t,9.12,11.38)
		var p := o+Vector2(-93,18).lerp(Vector2(141,-5),a)
		var q := o+Vector2(-38,65).lerp(Vector2(65,32),b)
		_hero(1,p,"berserker",-1 if t>=7.03 else 1,"run" if a>0 and a<1 else "idle",0,"冲锋" if a>0 and a<1 else "")
		_hero(1,q,"knight",-1 if t>=7.53 else 1,"run" if b>0 and b<1 else "idle",0,"跟进" if b>0 and b<1 else "")
		Props.draw(self,o+Vector2(-146,19),"barrel")

	func _temple(o: Vector2,t: float):
		var locks := [o+Vector2(-112,-9),o+Vector2(61,44)]
		var foot_a := _walking(t,0.74,2.5)-_walking(t,9.42,11.5)
		var foot_b := _walking(t,1.52,3.11)-_walking(t,9.80,11.85)
		var both := smoothstep(3.09,3.94,t) - smoothstep(9.35,10.17,t)
		var to_vault := _walking(t,3.99,5.78) - _walking(t,7.10,9.17)
		var rail := o+Vector2(25,-21)
		var axis := Vector2(1,0.5)
		var gate_a := rail-axis*36
		var gate_b := rail+axis*36
		var chest := o+Vector2(103,-36)
		var treasure := smoothstep(5.76,6.72,t)-smoothstep(10.21,11.67,t)
		Art.room(self,chest,"chest",t,treasure,0.83)
		_light(chest-Vector2(0,19),40,Color("#ffbf4b",treasure*0.56))
		for j in 12:
			var f := fposmod(t+j*0.234,1.0)
			var spark := chest + Vector2(26*sin(12.6*j+tick*2),-12-46*f)
			draw_rect(Rect2(spark,Vector2(2.4,2.4)),Color(AMBER,sin(PI*f)*treasure))
		for i in 2:
			var loc: Vector2 = locks[i]
			var contact: float = foot_a if i == 0 else foot_b
			var active := smoothstep(0.90,1.0,contact)
			var path := PackedVector2Array([loc,loc+Vector2(57,-28.5),gate_a] if i==0 else [loc,loc+Vector2(47,-23.5),gate_b])
			draw_polyline(path,INK,4)
			draw_polyline(path,Color("#876242").lerp(AMBER,active),2.0)
			for j in 2:
				var pulse := path[j].lerp(path[j+1],fposmod(tick*1.5,1))
				draw_circle(pulse,2.6,Color(PAPER,active))
			_light(loc,49,Color("#ffc352",0.13+active*0.4),0.65)
			Traps.Plates.draw(self,loc,"plate",0,0.98,t,active*0.40,1)
			if active>0.5:
				_ellipse(loc,Vector2(36,17),Color(AMBER,active),1.4)
		Wall.draw(self,gate_a-axis*45,gate_a-axis*10)
		Wall.draw(self,gate_b+axis*10,gate_b+axis*51)
		var worker := (o+Vector2(-54,39)).lerp(rail,to_vault*2) if to_vault<0.5 else rail.lerp(chest+Vector2(-30,3),to_vault*2-1)
		var pick := t>=5.78 and t<7.10
		var pose := "loot" if pick else ("run" if to_vault>0 and to_vault<1 else "idle")
		WireArt.gate(self,gate_a,gate_b,1.0-both)
		for a in [gate_a,gate_b]:
			_light(a-Vector2(0,29),17,Color("#ffe179",both*0.62))
		_hero(2,worker,"rogue",1 if t<7.10 else -1,pose,clampf((t-5.78)/1.32,0,1),"开宝箱" if pick else ("穿过闸门" if to_vault>0 and to_vault<1 else ""))
		var a: Vector2 = (o+Vector2(-74,-35)).lerp(locks[0],foot_a)
		var b: Vector2 = (o+Vector2(-14,78)).lerp(locks[1],foot_b)
		_hero(2,a,"paladin",-1 if foot_a>0 and foot_a<1 and t<3 else 1,"run" if foot_a>0 and foot_a<1 else "idle",0,"压住左板" if foot_a>=1 else "")
		_hero(2,b,"mage",1 if foot_b>0 and foot_b<1 and t<4 else -1,"run" if foot_b>0 and foot_b<1 else "idle",0,"压住右板" if foot_b>=1 else "")

	func _screen_for(p: Vector2) -> Vector2:
		return ((_origin+p*_scale-canvas_origin)/ratio).round()

	func _word(at: Vector2, value: String, c: Color, px: int, centered := false, border := 4):
		var face: Font = UI.strong
		var w := face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var base := (at+Vector2(-w*0.5 if centered else 0,px*0.36)).round()
		if border:
			draw_string_outline(face,base,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,border,Color("#04091a",c.a*0.92))
		draw_string(face,base,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

	func _crest(p: Vector2,i: int,unit: float,alpha := 1.0):
		var rows: Array = [
			["....x....","..xxxxx..","xxxxxxxxx","x..xxx..x","x...x...x","x...x...x",".x..x..x.",".xx.x.xx.","..xxxxx..","....x...."],
			[".......xx",".....xxxx","...xxxxx.","..xxxx.xx",".xxx.xx..",".xx.xx...","..xxx....",".xx......","x........","........."],
			[".x.....x.","xxx...xxx","xxxxxxxxx","x.xx.xx.x","xx.xxx.xx",".x.xxx.x.",".xx.x.xx.","..x...x..","..xxxxx..","....x...."]
		][i]
		for j in rows.size():
			for x in 9:
				if rows[j][x]=="x":
					draw_rect(Rect2((p+Vector2(x-4.5,j-5)*unit).round(),Vector2.ONE*unit),Color(TINT[i],alpha))

	func _tag(i: int,alpha: float):
		var p := _screen_for(_points[SQUAD[i]] + Vector2(0,-135 if i!=0 else -144))
		if p.x < 22 or p.x>1418 or p.y<74 or p.y>830:
			return
		var c := Color(TINT[i],alpha)
		var r := Rect2(p-Vector2(90,20),Vector2(180,40))
		var base := Color("#0b1628" if hover!=i+1 else "#233954",alpha*0.97)
		draw_rect(r.grow(2),Color(GROUND,alpha))
		draw_rect(r,base)
		draw_rect(r,c*Color(1,1,1,0.68),false,1.5)
		draw_rect(Rect2(r.position,Vector2(4,40)),c)
		draw_colored_polygon(PackedVector2Array([p+Vector2(-8,19),p+Vector2(8,19),p+Vector2(0,27)]),c)
		_crest(p+Vector2(-68,0),i,2.0,alpha)
		_word(p+Vector2(-49,0),NAMES[i],c,19,false,0)
		draw_line(p+Vector2(20,-8),p+Vector2(20,8),Color(c,alpha*0.48),1.0)
		var t := fposmod(tick,WAIT)
		var label := ""
		match i:
			0: label = "接近" if t<3 else ("拆弩" if t<6.76 else ("得手" if t<8.9 else "撤回"))
			1:
				var u := fposmod(t+6.0,WAIT)
				label = "瞄准" if u<3.63 else ("过刺阵" if u<11.4 else "归队")
			2: label = "踩板" if t<3.1 else ("开闸" if t<5.78 else ("取宝" if t<9.44 else "归队"))
		_word(p+Vector2(54,0),label,Color(PAPER,alpha),17,true,0)
		if alpha>0.4: hits[i+1] = r.grow(5)

	func _overlay():
		var near := smoothstep(0.48,0.84,zoom_level)
		if near<1.0:
			for i in 3:
				_tag(i,1.0-near)
		if near>0.02:
			for info in captions:
				if info[2]!=team: continue
				var p := _screen_for(info[0]) + Vector2(0,16+10*_scale)
				if p.x < 0 or p.x>1440 or p.y>811 or p.y<64: continue
				_word(p,info[1],Color(PAPER,near),18,true,6)
		var close := team >= 0 and zoom_level>0.57
		var heading := "勇闯地下城"
		var sub := "地牢全景"
		if close:
			heading = NAMES[team]
			sub = ROOM_NAME[team]
			_crest(Vector2(49,48),team,4.0)
		else:
			draw_texture_rect(Art.portrait("bell"),Rect2(17,16,64,64),false)
		var tint: Color = TINT[team] if close else AMBER
		_word(Vector2(83,47),heading,tint,29,false,5)
		var offset := 184 if close else 212
		draw_line(Vector2(offset,36),Vector2(offset,60),Color(tint,0.6),2.0)
		_word(Vector2(offset+20,47),sub,PAPER,21)
		if screening:
			return
		var base := Vector2(34,846)
		for i in 4:
			var p := base+Vector2(i*125,0)
			var r := Rect2(p-Vector2(8,21),Vector2(116,42))
			hits[i] = r
			var c: Color = AMBER if i==0 else TINT[i-1]
			var selected := team==i-1
			draw_rect(r,Color("#1a2c42ed") if hover==i else Color("#081323eb"))
			draw_rect(r,c if selected or hover==i else Color("#354863"),false,1.3)
			if selected: draw_rect(Rect2(r.position,Vector2(116,3)),c)
			_word(p+Vector2(11,0),str(i),c,16,true,0)
			if i>0:
				_crest(p+Vector2(37,0),i-1,2)
			_word(p+Vector2(73 if i else 61,0),"全景" if i==0 else NAMES[i-1].left(2),c if selected else PAPER,18,true,0)
		var z := Vector2(1387,846)
		for i in [4,5,6,7]:
			var pos: Vector2 = z+Vector2([-308,-147,0,-73][i-4],0)
			var r := Rect2(pos-Vector2([66,22,22,45][i-4],21),Vector2([132,44,44,90][i-4],42))
			hits[i] = r
			draw_rect(r,Color("#1a2c42ed") if hover==i else Color("#081323eb"))
			draw_rect(r,AMBER if hover==i else Color("#354863"),false,1.2)
			var name: String = ["空格  继续" if paused else "空格  暂停","−","+","%d%%" % roundi(sizing*100)][i-4]
			_word(pos,name,AMBER if i==7 else PAPER,22 if i in [5,6] else 18,true,0)
		_word(Vector2(1181,846),"人物",SLATE,17,true)
		_word(Vector2(756,846),"滚轮缩放     右键全景     R 重看",SLATE,17,true)
