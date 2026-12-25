extends Control
## Рисует общую геометрию границ, реки и дорог в координатах атласа 920×460.
const Journey = preload("res://scripts/journey.gd")
const CROWN = preload("res://assets/ui/icons/crown_emblem.png")
const LAND := {"meadow":"c9cd90", "bog":"88b5a8", "rocky_ridge":"bea893", "dark_forest":"76a183"}
const INK := Color("182f2a")
const PAPER := Color("ffedbf")

signal chosen(id: int)
var run: Journey
var selected: int
var polygons := {}

func _point(p: Vector2) -> Vector2:
	var phase := run.world_seed % 37
	return p + Vector2(sin(p.x * PI / 920) * (16*sin(p.y/57 + phase) + 5*sin(p.y/13)),
		sin(p.y * PI / 460) * (18*sin(p.x/68 + phase) + 5*sin(p.x/12)))

func _line(a: Vector2, b: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := maxi(1, ceili(a.distance_to(b)/5))
	for i in range(count+1):
		result.append(_point(a.lerp(b, float(i)/count)))
	return result

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for id in run.choices():
			if polygons.has(id) and Geometry2D.is_point_in_polygon(event.position, polygons[id]):
				chosen.emit(id)
				accept_event()
				return

func _land(n: Dictionary) -> void:
	var a: Rect2 = n.area
	var corners := [a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]
	var poly := PackedVector2Array()
	for i in range(4):
		var edge := _line(corners[i], corners[(i+1)%4])
		edge.resize(edge.size()-1)
		poly.append_array(edge)
	polygons[n.id] = poly
	draw_colored_polygon(poly, Color(LAND[n.biome]))
	poly.append(poly[0])
	draw_polyline(poly, Color("676b47"), 1.8, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = n.map_seed
	var tint := Color(0.1,0.23,0.15,0.36)
	for i in range(32):
		var p := _point(a.position + Vector2(rng.randf_range(14,a.size.x-14),rng.randf_range(14,a.size.y-14)))
		match n.biome:
			"dark_forest":
				draw_colored_polygon(PackedVector2Array([p+Vector2(-6,5),p+Vector2(0,-9),p+Vector2(6,5)]), tint)
				draw_line(p, p+Vector2(0,9), tint, 2)
			"rocky_ridge":
				draw_polyline(PackedVector2Array([p+Vector2(-9,6),p+Vector2(0,-8),p+Vector2(9,6)]), tint, 2)
			"bog":
				draw_line(p-Vector2(6,0),p+Vector2(6,0),tint,2)
				draw_line(p+Vector2(-3,5),p+Vector2(3,5),tint,2)
			_:
				draw_line(p,p+Vector2(3,-6),tint,2)
				draw_line(p,p+Vector2(-3,-5),tint,2)

func _text(pos: Vector2, text: String, height: int) -> void:
	var font := ThemeDB.fallback_font
	var start := Vector2(clampf(pos.x,85,835)-85,pos.y)
	draw_string_outline(font,start,text,HORIZONTAL_ALIGNMENT_CENTER,170,height,5,PAPER)
	draw_string(font,start,text,HORIZONTAL_ALIGNMENT_CENTER,170,height,INK)

func _draw() -> void:
	var visited := [0]
	for entry in run.history:
		visited.append(entry.id)
	for n in run.nodes:
		_land(n)
	var mid: Vector2 = run.nodes[3].area.get_center()
	var water := _line(Vector2(mid.x,0),Vector2(mid.x,460))
	draw_polyline(water,Color("3e7989"),15,true)
	draw_polyline(water,Color("97d1d2"),8,true)
	_text(Vector2(mid.x,26),"р. " + run.river,16)
	for n in run.nodes:
		var a: Rect2 = n.area
		for id in n.next:
			var b: Rect2 = run.nodes[id].area
			var joint := Vector2(a.end.x,(maxf(a.position.y,b.position.y)+minf(a.end.y,b.end.y))/2)
			var path := _line(a.get_center(),joint)
			path.append_array(_line(joint,b.get_center()))
			if visited.has(n.id) and visited.has(id):
				draw_polyline(path,Color("8a4123"),7,true)
			else:
				for k in range(1,path.size(),3):
					draw_line(path[k-1],path[mini(k+1,path.size()-1)],PAPER,4,true)
	for n in run.nodes:
		var p := _point(n.area.get_center())
		var available := run.choices().has(n.id)
		draw_circle(p,29 if n.id == selected else 23,Color("ffbc41") if n.id == selected else PAPER)
		draw_circle(p,20,INK if available else Color("556450"))
		if n.id == run.current():
			draw_texture_rect(CROWN,Rect2(p-Vector2(18,18),Vector2(36,36)),false)
		else:
			draw_string(ThemeDB.fallback_font,p+Vector2(-19,7),str(n.stage),HORIZONTAL_ALIGNMENT_CENTER,38,20,PAPER)
		_text(p+Vector2(0,-35),Journey.BIOMES[n.biome][0],15)
		_text(p+Vector2(0,50),n.title,17)
	draw_rect(Rect2(Vector2.ZERO,size),Color("c69856"),false,3)
