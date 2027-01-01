extends Node2D
## Мини-POI у тракта (этап «живой мир»): схрон / святилище / путевой камень.
## Одноразовое взаимодействие при приближении гоблина; не считается логовом.
## Модуль без class_name (preload).
const RunMetrics = preload("res://scripts/run_metrics.gd")
# р9: спрайты мини-POI (сундук, путевой камень); святилище пока процедурное.
const CACHE_TEX := preload("res://assets/textures/props/mini_cache.png")
const WAYSTONE_TEX := preload("res://assets/textures/props/mini_waystone.png")

var kind: String = "cache"
var used: bool = false

func setup(kind_ref: String, pos: Vector2) -> void:
	kind = kind_ref
	global_position = pos
	z_index = 2
	queue_redraw()

func _draw() -> void:
	if RunMetrics.data_only or used:
		return
	match kind:
		"shrine":
			draw_circle(Vector2.ZERO, 15.0, Color(0.25, 0.45, 0.40, 0.16))
			draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 20, Color(0.45, 0.90, 0.75, 0.9), 2.0)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(8, 4), Vector2(-8, 4)]), Color(0.55, 0.88, 0.72, 0.95))
		"well":
			# Колодец: каменный сруб и журавль (процедурно, пока без ассета).
			draw_rect(Rect2(-12, -8, 24, 18), Color(0.16, 0.13, 0.10, 0.95))
			draw_rect(Rect2(-10, -6, 20, 14), Color(0.44, 0.41, 0.35, 0.98))
			draw_circle(Vector2(0, 1), 6.0, Color(0.10, 0.18, 0.22, 0.98))
			draw_arc(Vector2(0, 1), 6.0, 0.0, TAU, 14, Color(0.62, 0.58, 0.48, 0.95), 1.5)
			draw_line(Vector2(-14, -10), Vector2(-14, -24), Color(0.36, 0.24, 0.13, 0.98), 2.5)
			draw_line(Vector2(-14, -24), Vector2(10, -15), Color(0.36, 0.24, 0.13, 0.98), 2.5)
			draw_line(Vector2(10, -15), Vector2(10, -6), Color(0.5, 0.42, 0.28, 0.95), 1.5)
		"mill":
			# Мельница: домик с крыльями.
			draw_rect(Rect2(-12, -6, 24, 20), Color(0.16, 0.11, 0.06, 0.95))
			draw_rect(Rect2(-10, -4, 20, 16), Color(0.55, 0.42, 0.24, 0.98))
			draw_colored_polygon(PackedVector2Array([Vector2(-14, -4), Vector2(0, -16), Vector2(14, -4)]), Color(0.62, 0.48, 0.28, 0.98))
			for k in range(4):
				var a: float = float(k) * PI * 0.5 + 0.4
				draw_line(Vector2.ZERO + Vector2(0, -12), Vector2(0, -12) + Vector2(cos(a), sin(a)) * 12.0, Color(0.88, 0.82, 0.66, 0.95), 2.0)
			draw_circle(Vector2(0, -12), 2.4, Color(0.28, 0.20, 0.12, 0.98))
		"tavern":
			# Таверна: домик с фонарём и кружкой.
			draw_rect(Rect2(-14, -6, 28, 20), Color(0.18, 0.12, 0.07, 0.95))
			draw_rect(Rect2(-12, -4, 24, 16), Color(0.58, 0.40, 0.22, 0.98))
			draw_colored_polygon(PackedVector2Array([Vector2(-16, -4), Vector2(0, -18), Vector2(16, -4)]), Color(0.48, 0.30, 0.18, 0.98))
			draw_rect(Rect2(-4, 2, 8, 10), Color(0.12, 0.08, 0.04, 0.95))
			draw_rect(Rect2(8, -2, 5, 7), Color(0.94, 0.80, 0.42, 0.95))
			draw_circle(Vector2(10.5, 3.5), 2.2, Color(0.96, 0.86, 0.50, 0.95))
		"waystone":
			if WAYSTONE_TEX != null:
				draw_texture_rect(WAYSTONE_TEX, Rect2(-22, -24, 44, 43), false)
			else:
				draw_rect(Rect2(-7, -18, 14, 26), Color(0.16, 0.16, 0.22, 0.95))
				draw_rect(Rect2(-5, -16, 10, 22), Color(0.42, 0.47, 0.62, 0.95))
				draw_arc(Vector2(0, -7), 3.2, 0.0, TAU, 12, Color(0.85, 0.90, 1.0, 0.95), 1.5)
		_:
			# cache: небольшой сундук/схрон с золотой обвязкой.
			if CACHE_TEX != null:
				draw_texture_rect(CACHE_TEX, Rect2(-20, -20, 40, 41), false)
			else:
				draw_rect(Rect2(-11, -7, 22, 15), Color(0.14, 0.09, 0.04, 0.95))
				draw_rect(Rect2(-9, -5, 18, 11), Color(0.46, 0.30, 0.13, 0.98))
				draw_rect(Rect2(-9, -1, 18, 3), Color(0.95, 0.78, 0.30, 0.95))
				draw_circle(Vector2(0, 0.5), 2.2, Color(0.95, 0.82, 0.36))
