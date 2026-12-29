extends Node2D

class_name PoiMarker
const RunMetrics = preload("res://scripts/run_metrics.gd")

@export var poi_type: String = "rat_nest" # rat_nest, brute_den, bandit_camp

const LAIR_TEXTURES := {
	"rat_nest": preload("res://assets/textures/lairs/lair_rat_nest.png"),
	"bandit_camp": preload("res://assets/textures/lairs/lair_bandit_camp.png"),
	"brute_den": preload("res://assets/textures/lairs/lair_brute_den.png"),
	"destroyed": preload("res://assets/textures/lairs/lair_destroyed.png"),
}
## Этап C: у новых логов пока нет собственных текстур — временно используем
## ближайшие по смыслу (до появления арта).
const LAIR_TEXTURE_ALIASES := {
	"rot_hollow": "rat_nest",
	"bog_hollow": "rat_nest",
	"ogre_cave": "brute_den",
	"rot_grove": "rat_nest",
	"troll_ravine": "brute_den",
}

func _draw() -> void:
	if RunMetrics.data_only:
		return
	var tex_key: String = str(LAIR_TEXTURE_ALIASES.get(poi_type, poi_type))
	if LAIR_TEXTURES.has(tex_key):
		var tex: Texture2D = LAIR_TEXTURES[tex_key]
		if tex != null:
			draw_texture_rect(tex, Rect2(-44, -56, 88, 88), false)
			return
	match poi_type:
		"rat_nest":
			draw_circle(Vector2(0, 0), 14, Color(0.35, 0.28, 0.2, 0.9))
			draw_circle(Vector2(0, -2), 7, Color(0.12, 0.1, 0.08, 0.9))
			for i in range(5):
				var a := float(i) * TAU / 5.0
				draw_circle(Vector2(cos(a)*9, sin(a)*6), 2.0, Color(0.45,0.38,0.3,0.9))
		"brute_den":
			draw_arc(Vector2(0, 4), 16, PI, TAU, 16, Color(0.3,0.28,0.26,0.95), 3.0)
			draw_rect(Rect2(-16, 2, 32, 10), Color(0.25,0.22,0.2,0.9))
			draw_circle(Vector2(0, 4), 7, Color(0.08,0.07,0.07,0.95))
			draw_circle(Vector2(8, -6), 3, Color(0.75,0.72,0.68,0.8))
		"bandit_camp":
			# tents
			var t1 := PackedVector2Array([Vector2(-18,8), Vector2(-8,-8), Vector2(2,8)])
			var t2 := PackedVector2Array([Vector2(2,8), Vector2(12,-6), Vector2(22,8)])
			draw_colored_polygon(t1, Color(0.45,0.35,0.2,0.9))
			draw_colored_polygon(t2, Color(0.5,0.38,0.22,0.9))
			# fire
			draw_circle(Vector2(-2, 10), 4, Color(0.9,0.45,0.15,0.9))
			draw_circle(Vector2(-2, 8), 2.5, Color(1.0,0.8,0.2,0.9))
		"boss_poi":
			# Босс-POI: тёмный ромб с фиолетовой обводкой и «глазами».
			var pts := PackedVector2Array([Vector2(0, -18), Vector2(15, 0), Vector2(0, 18), Vector2(-15, 0)])
			draw_colored_polygon(pts, Color(0.12, 0.05, 0.16, 0.85))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.82, 0.37, 0.98, 0.95), 2.5)
			draw_circle(Vector2(-4.5, -2.0), 2.2, Color(1.0, 0.82, 0.92))
			draw_circle(Vector2(4.5, -2.0), 2.2, Color(1.0, 0.82, 0.92))
		"destroyed":
			draw_circle(Vector2(0, 2), 13, Color(0.22, 0.20, 0.19, 0.75))
			for i in range(4):
				var a := float(i) * TAU / 4.0 + 0.4
				draw_rect(Rect2(cos(a)*7 - 3, sin(a)*5 - 2, 6, 4), Color(0.38, 0.35, 0.32, 0.9))
		_:
			draw_circle(Vector2(0,0), 8, Color(0.5,0.2,0.2,0.8))
