extends Node2D

var faiscas: Array[Dictionary] = []
var tempo: float = 0.0
var luz: PointLight2D
var cor_quente: Color = Color("#ffd477")


static func emitir(contexto: Node, ponto: Vector2, direcao: Vector2, cor: Color, quantidade: int) -> void:
	if not is_instance_valid(contexto) or not contexto.is_inside_tree():
		return
	var fase := contexto.get_tree().current_scene
	if fase == null:
		return
	var efeito = (load("res://faiscas_bloqueio.gd") as GDScript).new()
	fase.add_child(efeito)
	efeito.global_position = ponto
	efeito.iniciar(direcao, cor, quantidade)


func iniciar(direcao: Vector2, cor: Color, quantidade: int) -> void:
	z_index = 40
	cor_quente = cor
	var eixo := direcao.normalized()
	if eixo.is_zero_approx():
		eixo = Vector2.RIGHT
	for i in range(clampi(quantidade, 8, 80)):
		var longa := randf() < 0.22
		var vel := eixo.rotated(randf_range(-1.35, 1.35)) * randf_range(170.0, 540.0)
		vel.y -= randf_range(20.0, 110.0)
		faiscas.append({
			"pos": Vector2(randf_range(-3, 3), randf_range(-3, 3)),
			"vel": vel, "idade": 0.0,
			"vida": randf_range(0.35, 0.7) if longa else randf_range(0.14, 0.38),
			"largura": randf_range(1.0, 2.1) if longa else randf_range(0.6, 1.4),
			"rastro": randf_range(0.025, 0.05),
			"bateu": false
		})
	_criar_luz()
	queue_redraw()


func _criar_luz() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.3, Color(1, 1, 1, 0.55))
	var textura := GradientTexture2D.new()
	textura.gradient = grad
	textura.width = 128
	textura.height = 128
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	luz = PointLight2D.new()
	luz.texture = textura
	luz.texture_scale = 1.6
	luz.color = cor_quente
	luz.energy = 1.5
	add_child(luz)


func _physics_process(delta: float) -> void:
	tempo += delta
	if is_instance_valid(luz):
		luz.energy = 1.5 * (1.0 - smoothstep(0.0, 0.14, tempo))
		luz.visible = tempo < 0.14
	var espaco := get_world_2d().direct_space_state
	for i in range(faiscas.size() - 1, -1, -1):
		var f: Dictionary = faiscas[i]
		var idade: float = f["idade"] + delta
		if idade >= float(f["vida"]):
			faiscas.remove_at(i)
			continue
		var pos: Vector2 = f["pos"]
		var vel: Vector2 = f["vel"]
		vel.y += 920.0 * delta
		vel.x *= maxf(0.0, 1.0 - 0.55 * delta)
		var destino := pos + vel * delta
		var consulta := PhysicsRayQueryParameters2D.create(to_global(pos), to_global(destino), 1)
		var colisao := espaco.intersect_ray(consulta)
		if not colisao.is_empty():
			if bool(f["bateu"]):
				faiscas.remove_at(i)
				continue
			var normal: Vector2 = colisao["normal"]
			destino = to_local(Vector2(colisao["position"]) + normal * 1.5)
			vel = vel.bounce(normal) * 0.4
			f["bateu"] = true
		f["pos"] = destino
		f["vel"] = vel
		f["idade"] = idade
	queue_redraw()
	if faiscas.is_empty():
		queue_free()


func _draw() -> void:
	# Clarão rápido no ponto de contato.
	if tempo < 0.12:
		var brilho := 1.0 - tempo / 0.12
		draw_circle(Vector2.ZERO, 11.0 * brilho + 1.0, Color(cor_quente, 0.14 * brilho))
		draw_circle(Vector2.ZERO, 4.0 * brilho + 0.5, Color(1, 0.94, 0.72, brilho))
		for j in range(6):
			var d := Vector2.RIGHT.rotated(float(j) * TAU / 6.0 + 0.2)
			draw_line(d * 2.0, d * (5.0 + 12.0 * brilho), Color(1, 0.83, 0.43, brilho), 1.1, true)
	for f in faiscas:
		var pos: Vector2 = f["pos"]
		var vel: Vector2 = f["vel"]
		var idade: float = f["idade"]
		var progresso := clampf(idade / float(f["vida"]), 0.0, 1.0)
		var alpha := 1.0 - smoothstep(0.58, 1.0, progresso)
		var cor := Color(1.0, 0.96, 0.77).lerp(cor_quente, minf(progresso * 2.5, 1.0))
		cor = cor.lerp(Color("#e34b13"), smoothstep(0.28, 1.0, progresso))
		var cauda := pos - vel * float(f["rastro"]) * (1.0 - progresso * 0.55)
		var largura: float = f["largura"] * alpha
		var halo := cor
		halo.a = 0.22 * alpha
		draw_line(cauda, pos, halo, largura * 3.4, true)
		cor.a = alpha
		draw_line(cauda.lerp(pos, 0.28), pos, cor, maxf(0.5, largura), true)
		draw_circle(pos, maxf(0.5, largura * 0.65), cor, true, -1.0, true)
