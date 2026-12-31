extends Node2D

# Efeito visual independente. A máscara 1 corresponde ao chão da cena atual.
const MASCARA_CHAO: int = 1
const VIDA_POCA: float = 35.0
const MAX_POCAS: int = 8

var gotas: Array[Dictionary] = []
var pocas: Array[Dictionary] = []
var tinta: Color = Color("#8e101c")


static func emitir(contexto: Node, ponto: Vector2, direcao: Vector2, cor: Color, quantidade: int) -> void:
	if not is_instance_valid(contexto) or not contexto.is_inside_tree():
		return
	var fase := contexto.get_tree().current_scene
	if fase == null:
		return
	var efeito = (load("res://sangue_impacto.gd") as GDScript).new()
	fase.add_child(efeito)
	efeito.global_position = Vector2.ZERO
	efeito.z_index = 0
	efeito.configurar(ponto, direcao, cor, quantidade)


func configurar(ponto: Vector2, direcao: Vector2, cor: Color, quantidade: int) -> void:
	tinta = cor
	var base := direcao.normalized()
	if base.is_zero_approx():
		base = Vector2.RIGHT
	for i in range(clampi(quantidade * 2, 12, 90)):
		var grande := randf() < 0.22
		var raio := randf_range(2.0, 3.8) if grande else randf_range(0.7, 2.0)
		var vel := base.rotated(randf_range(-1.0, 1.0)) * randf_range(110.0, 340.0)
		vel.y -= randf_range(15.0, 95.0)
		var cor_gota := tinta.lerp(Color("#430910"), randf_range(0.0, 0.42))
		gotas.append({
			"pos": ponto + Vector2(randf_range(-7, 7), randf_range(-9, 9)),
			"vel": vel, "raio": raio, "idade": 0.0,
			"cor": cor_gota, "poca": grande or randf() < 0.14
		})
	queue_redraw()


func _physics_process(delta: float) -> void:
	var espaco := get_world_2d().direct_space_state
	for i in range(gotas.size() - 1, -1, -1):
		var g: Dictionary = gotas[i]
		var pos: Vector2 = g["pos"]
		var vel: Vector2 = g["vel"]
		var idade: float = g["idade"] + delta
		vel.y += 850.0 * delta
		var destino := pos + vel * delta
		var consulta := PhysicsRayQueryParameters2D.create(pos, destino, MASCARA_CHAO)
		consulta.collide_with_areas = false
		var colisao := espaco.intersect_ray(consulta)
		if not colisao.is_empty():
			var normal: Vector2 = colisao["normal"]
			if normal.y < -0.55 and bool(g["poca"]) and pocas.size() < MAX_POCAS:
				var contato: Vector2 = colisao["position"]
				_criar_poca(contato + normal * 0.8, normal, float(g["raio"]))
			gotas.remove_at(i)
		elif idade > 1.8:
			gotas.remove_at(i)
		else:
			g["pos"] = destino
			g["vel"] = vel
			g["idade"] = idade
	for i in range(pocas.size() - 1, -1, -1):
		pocas[i]["idade"] = float(pocas[i]["idade"]) + delta
		if float(pocas[i]["idade"]) >= VIDA_POCA:
			pocas.remove_at(i)
	queue_redraw()
	if gotas.is_empty() and pocas.is_empty():
		queue_free()


func _criar_poca(pos: Vector2, normal: Vector2, raio: float) -> void:
	# A borda acompanha a inclinação do polígono do chão.
	var largura := raio * randf_range(2.2, 3.8)
	var altura := largura * randf_range(0.16, 0.27)
	var borda := PackedVector2Array()
	var fase := randf_range(0.0, TAU)
	for j in range(28):
		var a := TAU * float(j) / 28.0
		var r := 1.0 + 0.12 * sin(a * 3.0 + fase) + 0.08 * sin(a * 7.0 - fase)
		borda.append(Vector2(cos(a) * largura * r, sin(a) * altura * r))
	pocas.append({"pos": pos, "angulo": normal.angle() + PI / 2.0,
		"borda": borda, "idade": 0.0, "cor": tinta.lerp(Color("#40070d"), randf_range(0.25, 0.55))})


func _draw() -> void:
	for p in pocas:
		var idade: float = p["idade"]
		var alpha := 1.0 - smoothstep(VIDA_POCA - 7.0, VIDA_POCA, idade)
		var cor: Color = p["cor"]
		cor.a = 0.86 * alpha
		var crescimento := lerpf(0.55, 1.0, minf(idade / 0.4, 1.0))
		draw_set_transform(p["pos"], float(p["angulo"]), Vector2.ONE * crescimento)
		draw_colored_polygon(p["borda"], cor)
		draw_set_transform(Vector2.ZERO)
	for g in gotas:
		var pos: Vector2 = g["pos"]
		var vel: Vector2 = g["vel"]
		var raio: float = g["raio"]
		var cor: Color = g["cor"]
		var rastro := cor
		rastro.a = 0.48
		draw_line(pos - vel * 0.018, pos, rastro, maxf(0.6, raio * 0.65), true)
		draw_set_transform(pos, vel.angle(), Vector2(1.55, 0.83))
		draw_circle(Vector2.ZERO, raio, cor, true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
