extends CharacterBody2D

@export var speed := 220.0
@export var jump_velocity := -420.0
@export var vida_maxima: int = 100

@export_group("Reinicio")
@export var tempo_reinicio := 2.0

@export_group("Alinhamento do sprite")
@export var sprite_offset_direita := 47.0
@export var sprite_offset_esquerda := -47.0

@export_group("Efeitos de impacto")
@export_range(1, 80) var quantidade_sangue: int = 18
@export_range(1, 80) var quantidade_faiscas: int = 22
@export_range(0.05, 0.5) var tempo_flash: float = 0.12
@export_range(12, 48) var tamanho_numero: int = 24
@export var distancia_escudo: float = 22.0
@export var ponto_escudo_sprite: Vector2 = Vector2(-7, 25)
@export var cor_sangue: Color = Color("#8e101c")
@export var cor_faiscas: Color = Color("#ffd477")

@export_group("Poeira")
@export var poeira_ativa: bool = true
@export_range(0.06, 0.5, 0.01) var intervalo_poeira_corrida: float = 0.14
@export_range(1, 20) var quantidade_corrida: int = 6
@export_range(1, 40) var quantidade_salto: int = 14
@export_range(1, 50) var quantidade_impacto_chao: int = 22
@export var cor_poeira: Color = Color("#b3a08a")

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var player_shape: CollisionShape2D = $CollisionShape2D
@onready var attack_hitbox: Area2D = $AtaqueHitbox
@onready var attack_shape: CollisionShape2D = $AtaqueHitbox/CollisionShape2D

var gravity: float = float(
	ProjectSettings.get_setting("physics/2d/default_gravity")
)

var vida_atual: int
var morto := false
var defendendo := false
var reiniciando := false

var attack_area_position_x := 0.0
var attack_hitbox_distance_x := 0.0
var attack_hitbox_active := false

var material_flash: ShaderMaterial
var tween_flash: Tween
var textura_gota: ImageTexture
var textura_faisca: ImageTexture
var textura_poeira: ImageTexture
var recarga_poeira: float = 0.0


func _ready() -> void:
	_preparar_efeitos()
	_preparar_poeira()
	vida_atual = vida_maxima
	morto = false
	reiniciando = false

	anim.centered = true

	anim.sprite_frames.set_animation_loop("dead", false)
	anim.sprite_frames.set_animation_loop("defense", false)

	anim.animation_finished.connect(_ao_terminar_animacao)

	attack_hitbox.monitoring = false
	attack_shape.disabled = true

	attack_area_position_x = attack_hitbox.position.x

	var attack_shape_x_in_player := (
		attack_area_position_x + attack_shape.position.x
	)

	attack_hitbox_distance_x = absf(
		attack_shape_x_in_player - player_shape.position.x
	)

	_update_sprite_alignment()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

	# Impede o jogador morto de executar comandos.
	if morto:
		velocity.x = 0.0
		move_and_slide()
		return

	var direction := Input.get_axis("ui_left", "ui_right")

	if direction != 0.0:
		anim.flip_h = direction < 0.0

	_update_sprite_alignment()
	_update_attack_hitbox_position()

	var attack_active := anim.is_playing() and (
		anim.animation == "atack"
		or anim.animation == "atack+jump"
	)

	defendendo = (
		Input.is_action_pressed("defense")
		and is_on_floor()
		and not attack_active
	)

	if (
		Input.is_action_just_pressed("attack")
		and not defendendo
		and not attack_active
	):
		var attack_animation := "atack"

		if not is_on_floor():
			attack_animation = "atack+jump"

		if anim.sprite_frames.has_animation(attack_animation):
			anim.play(attack_animation)

			_set_attack_hitbox(true)
			attack_hitbox_active = true
			attack_active = true

	if attack_hitbox_active and not attack_active:
		_set_attack_hitbox(false)
		attack_hitbox_active = false

	if defendendo:
		velocity.x = 0.0

		if anim.animation != &"defense":
			anim.play("defense")

	elif attack_active:
		if anim.animation == "atack":
			velocity.x = 0.0
		else:
			velocity.x = direction * speed

	else:
		if (
			Input.is_action_just_pressed("ui_accept")
			and is_on_floor()
		):
			velocity.y = jump_velocity

		velocity.x = direction * speed

		if not is_on_floor() or velocity.y < 0.0:
			if anim.animation != &"jump":
				anim.play("jump")

		elif direction != 0.0:
			if anim.animation != &"walk" or not anim.is_playing():
				anim.play("walk")

		else:
			if anim.animation != &"idle" or not anim.is_playing():
				anim.play("idle")

	var estava_no_chao := is_on_floor()
	var subindo := velocity.y < 0.0
	var ponto_anterior := _posicao_poeira()
	move_and_slide()
	_atualizar_poeira(delta, estava_no_chao, subindo, ponto_anterior)


func inimigo_na_frente(origem: Vector2) -> bool:
	var lado_inimigo := (
		origem.x - player_shape.global_position.x
	)

	var frente := -1.0 if anim.flip_h else 1.0

	return lado_inimigo * frente > 0.0


func receber_dano(quantidade: int, origem: Vector2) -> void:
	if morto or quantidade <= 0:
		return

	var escudo_levantado := (
		defendendo
		and Input.is_action_pressed("defense")
	)

	if escudo_levantado and inimigo_na_frente(origem):
		var frente := -1.0 if anim.flip_h else 1.0
		var ponto_local := ponto_escudo_sprite
		if anim.flip_h:
			ponto_local.x = -ponto_local.x
		var ponto := anim.to_global(ponto_local)
		call_deferred("_criar_particulas", ponto, Vector2(frente, -0.5), true)
		_solicitar_pausa_impacto()
		print("Golpe bloqueado pelo escudo")
		return

	var vida_anterior := vida_atual
	vida_atual = maxi(vida_atual - quantidade, 0)
	var dano_real := vida_anterior - vida_atual
	if dano_real > 0:
		_efeito_dano(origem, dano_real)

	print("Vida do jogador: ", vida_atual, "/", vida_maxima)

	if vida_atual <= 0:
		morrer()


func _preparar_poeira() -> void:
	# Textura suave e irregular para as pequenas nuvens.
	var imagem := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var p := Vector2(x - 15.5, y - 15.5) / 15.5
			var borda := maxf(1.0 - p.length(), 0.0)
			var ruido := 0.8 + 0.2 * sin(x * 1.7 + sin(y * 1.3))
			var alfa := borda * borda * ruido
			imagem.set_pixel(x, y, Color(1, 1, 1, alfa))
	textura_poeira = ImageTexture.create_from_image(imagem)


func _posicao_poeira() -> Vector2:
	var capsula := player_shape.shape as CapsuleShape2D
	if capsula:
		return player_shape.to_global(Vector2(0, capsula.height * 0.5))
	return player_shape.global_position


func _atualizar_poeira(
	delta: float, estava_no_chao: bool, subindo: bool, ponto_anterior: Vector2
) -> void:
	if not poeira_ativa:
		return
	recarga_poeira = maxf(recarga_poeira - delta, 0.0)
	var no_chao := is_on_floor()
	var movimento := get_real_velocity().x
	var sentido := signf(movimento)
	if sentido == 0.0:
		sentido = -1.0 if anim.flip_h else 1.0

	if estava_no_chao and not no_chao and subindo:
		call_deferred("_criar_poeira", ponto_anterior, Vector2(0, -1), quantidade_salto, 1.0)
	elif not estava_no_chao and no_chao:
		call_deferred("_criar_poeira", _posicao_poeira(), Vector2(0, -1), quantidade_impacto_chao, 1.35)
	elif no_chao and not defendendo and absf(movimento) > 30.0 and recarga_poeira <= 0.0:
		var ponto := _posicao_poeira() + Vector2(-sentido * 9.0, 0)
		call_deferred("_criar_poeira", ponto, Vector2(-sentido, -0.35), quantidade_corrida, 0.65)
		recarga_poeira = intervalo_poeira_corrida


func _criar_poeira(posicao: Vector2, direcao: Vector2, quantidade: int, intensidade: float) -> void:
	if not is_inside_tree() or not poeira_ativa or textura_poeira == null:
		return
	var fase := get_tree().current_scene
	if fase == null:
		return
	var po := CPUParticles2D.new()
	po.emitting = false
	po.one_shot = true
	po.explosiveness = 0.9
	po.amount = quantidade
	po.lifetime = 0.55
	po.texture = textura_poeira
	po.direction = direcao.normalized()
	po.spread = 75.0
	po.gravity = Vector2(0, 70)
	po.initial_velocity_min = 20.0 * intensidade
	po.initial_velocity_max = 65.0 * intensidade
	po.scale_amount_min = 0.35 * intensidade
	po.scale_amount_max = 0.9 * intensidade
	po.color = cor_poeira
	po.z_index = 0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.add_point(0.35, Color(1, 1, 1, 0.65))
	fade.set_color(2, Color(1, 1, 1, 0))
	po.color_ramp = fade
	po.finished.connect(po.queue_free)
	fase.add_child(po)
	po.global_position = posicao
	po.emitting = true


func _preparar_efeitos() -> void:
	var gota := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	var faisca := Image.create_empty(20, 6, false, Image.FORMAT_RGBA8)
	gota.fill(Color.TRANSPARENT)
	faisca.fill(Color.TRANSPARENT)
	for y in range(12):
		for x in range(12):
			if Vector2(x - 5.5, y - 5.5).length() <= 5.5:
				gota.set_pixel(x, y, Color.WHITE)
	for y in range(6):
		for x in range(20):
			var largura := 2.5 * (1.0 - absf(x - 9.5) / 10.0)
			if absf(y - 2.5) <= largura:
				faisca.set_pixel(x, y, Color.WHITE)
	textura_gota = ImageTexture.create_from_image(gota)
	textura_faisca = ImageTexture.create_from_image(faisca)

	var shader_flash := Shader.new()
	shader_flash.code = """
shader_type canvas_item;
uniform float intensidade = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.85, 0.75), intensidade);
}
"""
	material_flash = ShaderMaterial.new()
	material_flash.shader = shader_flash
	anim.material = material_flash


func _efeito_dano(origem: Vector2, dano: int) -> void:
	if tween_flash:
		tween_flash.kill()
	material_flash.set_shader_parameter("intensidade", 0.85)
	tween_flash = create_tween()
	tween_flash.tween_method(_ajustar_flash, 0.85, 0.0, tempo_flash)

	var sentido := signf(player_shape.global_position.x - origem.x)
	if sentido == 0.0:
		sentido = -1.0 if anim.flip_h else 1.0
	var ponto := player_shape.global_position
	call_deferred("_criar_particulas", ponto, Vector2(sentido, -0.35), false)
	call_deferred("_mostrar_numero", ponto, dano)
	_solicitar_pausa_impacto()


func _ajustar_flash(valor: float) -> void:
	material_flash.set_shader_parameter("intensidade", valor)


func _criar_particulas(posicao: Vector2, direcao: Vector2, bloqueio: bool) -> void:
	if not is_inside_tree():
		return
	if bloqueio:
		preload("res://faiscas_bloqueio.gd").emitir(
			self, posicao, direcao, cor_faiscas, quantidade_faiscas
		)
	else:
		preload("res://sangue_impacto.gd").emitir(
			self, posicao, direcao, cor_sangue, quantidade_sangue
		)

func _mostrar_numero(posicao: Vector2, dano: int) -> void:
	if not is_inside_tree():
		return
	var fase := get_tree().current_scene
	if fase == null:
		return
	var numero := Label.new()
	numero.text = "-%d" % dano
	numero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.add_theme_font_size_override("font_size", tamanho_numero)
	numero.add_theme_color_override("font_color", Color("#ffb3a5"))
	numero.add_theme_color_override("font_outline_color", Color("#350b10"))
	numero.add_theme_constant_override("outline_size", 5)
	numero.z_index = 100
	fase.add_child(numero)
	numero.size = Vector2(100, 40)
	numero.global_position = posicao + Vector2(-50, -55)
	var inicio := numero.global_position
	var anim_numero := numero.create_tween()
	anim_numero.tween_property(numero, "global_position", inicio + Vector2(0, -55), 0.7)
	anim_numero.parallel().tween_property(numero, "modulate:a", 0.0, 0.4).set_delay(0.3)
	anim_numero.tween_callback(numero.queue_free)


func _solicitar_pausa_impacto() -> void:
	# Usa a mesma pausa do script atualizado do lobisomem.
	var lobo := get_node_or_null("../Lobisomen")
	if lobo and lobo.has_method("_pausa_de_impacto"):
		lobo.call("_pausa_de_impacto")


func morrer() -> void:
	if morto:
		return

	morto = true
	defendendo = false

	velocity.x = 0.0

	attack_hitbox_active = false
	_set_attack_hitbox(false)

	anim.stop()

	# Primeiro executa a animação de morte.
	if (
		anim.sprite_frames.has_animation("dead")
		and anim.sprite_frames.get_frame_count("dead") > 0
	):
		anim.play("dead")
	else:
		_reiniciar_fase()


func _ao_terminar_animacao() -> void:
	if morto and anim.animation == &"dead":
		_reiniciar_fase()


func _reiniciar_fase() -> void:
	if reiniciando:
		return

	reiniciando = true

	# Aguarda antes de recarregar a fase.
	await get_tree().create_timer(tempo_reinicio).timeout

	if not is_inside_tree():
		return

	var erro := get_tree().reload_current_scene()

	if erro != OK:
		push_error("Não foi possível reiniciar a fase.")
		reiniciando = false


func _update_sprite_alignment() -> void:
	var ajuste := sprite_offset_direita

	if anim.flip_h:
		ajuste = sprite_offset_esquerda

	anim.position.x = player_shape.position.x + ajuste


func _update_attack_hitbox_position() -> void:
	var direction_sign := -1.0 if anim.flip_h else 1.0

	attack_shape.position.x = (
		player_shape.position.x
		- attack_area_position_x
		+ direction_sign * attack_hitbox_distance_x
	)


func _set_attack_hitbox(active: bool) -> void:
	attack_hitbox.set_deferred("monitoring", active)
	attack_shape.set_deferred("disabled", not active)
