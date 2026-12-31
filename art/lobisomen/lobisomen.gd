extends CharacterBody2D

@export_group("Vida")
@export var vida_maxima: int = 100
@export var dano_por_golpe: int = 10

@export_group("Movimento")
@export var velocidade: float = 100.0
@export var tempo_parado: float = 0.6
@export var alcance_visao: float = 420.0

@export_group("Saltos")
@export var distancia_minima_pulo: float = 200.0
@export var forca_pulo: float = 650.0
@export var velocidade_pulo: float = 260.0
@export var intervalo_pulos: float = 3.2

@export_group("Ataques")
@export var alcance_ataque: float = 160.0
@export var alcance_ataque_chao: float = 150.0
@export var dano_ataque: int = 10
@export var distancia_hitbox: float = 65.0
@export var distancia_hitbox_chao: float = 140.0
@export var altura_hitbox: float = 0.0
@export_range(0, 80, 1) var margem_tras_chao: float = 30.0
@export_range(20, 150, 1) var altura_area_chao: float = 70.0
@export_range(65, 180) var altura_sensor: float = 100.0
@export var distancia_parada_correndo: float = 90.0
@export var velocidade_ataque_correndo: float = 260.0

@export_subgroup("Ataque correndo")
@export var inicio_run: int = 1
@export var fim_run: int = 5

@export_subgroup("Ataque no chão")
@export var inicio_chao: int = 3
@export var fim_chao: int = 10

@export_group("Efeito de impacto")
@export_range(1, 80) var quantidade_sangue: int = 24
@export_range(0.05, 0.5) var tempo_flash: float = 0.14
@export_range(0.2, 1.5) var duracao_sangue: float = 0.6
@export var cor_sangue: Color = Color("#8e101c")
@export var cor_flash: Color = Color("#fff0d4")

@export_group("Poeira")
@export var poeira_ativa: bool = true
@export_range(0.06, 0.5, 0.01) var intervalo_poeira_corrida: float = 0.12
@export_range(1, 25) var quantidade_corrida: int = 9
@export_range(1, 50) var quantidade_salto: int = 20
@export_range(1, 70) var quantidade_impacto_chao: int = 32
@export var cor_poeira: Color = Color("#b3a08a")

@export_group("Número e pausa de impacto")
@export var mostrar_dano: bool = true
@export_range(0.0, 0.15, 0.01) var duracao_pausa: float = 0.05
@export_range(12, 48) var tamanho_numero: int = 24

@export_group("Evasão e defesa")
@export_range(2, 10) var hits_para_evadir: int = 3
@export_range(0.2, 3.0, 0.1) var janela_sequencia: float = 1.0
@export_range(100, 700, 10) var forca_evasao: float = 450.0
@export_range(50, 600, 10) var velocidade_evasao: float = 340.0
@export_range(60, 400, 10) var distancia_evasao: float = 170.0
@export_range(0.2, 5.0, 0.1) var tempo_defensivo: float = 1.5
@export_range(1.1, 3.0, 0.1) var multiplicador_corrida_fuga: float = 1.6
@export_range(40, 500, 10) var distancia_corrida_fuga: float = 180.0
@export_range(0.3, 5.0, 0.1) var tempo_max_corrida_fuga: float = 2.2
@export_range(0.0, 6.0, 0.1) var tempo_agressivo_retorno: float = 2.0
@export_range(1.0, 2.5, 0.1) var multiplicador_agressivo: float = 1.35

# Compartilhada entre lobisomens para evitar pausas sobrepostas.
static var pausa_impacto_ativa: bool = false
var controla_pausa: bool = false
var escala_anterior: float = 1.0

enum Estado {
	NORMAL,
	PAUSA,
	PULO,
	ATAQUE,
	DANO,
	EVASAO,
	FUGA_CORRENDO,
	DEFENSIVA,
	MORTE
}

var estado: Estado = Estado.NORMAL
var vida_atual: int

var direcao: float = 1.0
var direcao_pulo: float = 1.0

var pausa_restante: float = 0.0
var recarga_ataque: float = 0.0
var recarga_pulo: float = 0.0

var pulo_em_andamento: bool = false
var hitbox_ativa: bool = false
var atingidos: Array[Node2D] = []
var hits_seguidos: int = 0
var tempo_sequencia: float = 0.0
var tempo_evasao: float = 0.0
var origem_evasao_x: float = 0.0
var direcao_evasao: float = 0.0
var defesa_restante: float = 0.0
var origem_fuga_x: float = 0.0
var tempo_fuga: float = 0.0
var agressividade_restante: float = 0.0
var sensor_ataque: Area2D
var forma_sensor: CollisionShape2D
var retangulo_sensor: RectangleShape2D
var forma_ataque_original: Shape2D
var posicao_forma_original: Vector2
var forma_area_chao: RectangleShape2D

var material_flash: ShaderMaterial
var tween_flash: Tween
var textura_gota: ImageTexture
var textura_poeira: ImageTexture
var recarga_poeira: float = 0.0

var gravidade: float = float(
	ProjectSettings.get_setting(
		"physics/2d/default_gravity"
	)
)

@onready var animacao: AnimatedSprite2D = $AnimatedSprite2D
@onready var corpo: CollisionShape2D = $CollisionShape2D
@onready var hitbox: Area2D = $AtaqueHitbox

@onready var forma_hitbox: CollisionShape2D = (
	$AtaqueHitbox/CollisionShape2D
)

@onready var jogador: Node2D = get_node_or_null(
	"../Jogador"
) as Node2D


func _ready() -> void:
	vida_atual = vida_maxima
	_preparar_poeira()
	forma_ataque_original = forma_hitbox.shape
	posicao_forma_original = forma_hitbox.position
	forma_area_chao = RectangleShape2D.new()
	_criar_sensor_ataque()

	_preparar_efeitos()

	for nome in [
		&"hurt",
		&"jump",
		&"run_attack",
		&"attack_chão",
		&"dead"
	]:
		if animacao.sprite_frames.has_animation(nome):
			animacao.sprite_frames.set_animation_loop(
				nome, false
			)

	animacao.animation_finished.connect(
		_ao_terminar_animacao
	)

	hitbox.body_entered.connect(_ao_atingir_corpo)

	hitbox.collision_layer = 0
	hitbox.collision_mask = 2
	hitbox.monitoring = false
	forma_hitbox.disabled = true

	var ataque_jogador := get_node_or_null(
		"../Jogador/AtaqueHitbox"
	) as Area2D

	if ataque_jogador:
		ataque_jogador.body_entered.connect(
			_ao_ataque_entrar
		)

	_posicionar_hitbox()
	_tocar_animacao("idle")


# PREPARAÇÃO DOS EFEITOS

func _preparar_efeitos() -> void:
	# Cria um pequeno círculo branco para as partículas.
	var imagem := Image.create_empty(
		12, 12, false, Image.FORMAT_RGBA8
	)

	imagem.fill(Color.TRANSPARENT)

	for y in range(12):
		for x in range(12):
			var distancia := Vector2(
				x - 5.5, y - 5.5
			).length()

			if distancia <= 5.5:
				imagem.set_pixel(x, y, Color.WHITE)

	textura_gota = ImageTexture.create_from_image(imagem)

	# Shader que ilumina o sprite durante o impacto.
	var shader_flash := Shader.new()

	shader_flash.code = """
shader_type canvas_item;

uniform float intensidade = 0.0;
uniform vec4 cor_flash : source_color = vec4(1.0);

void fragment() {
	COLOR.rgb = mix(
		COLOR.rgb,
		cor_flash.rgb,
		intensidade
	);
}
"""

	material_flash = ShaderMaterial.new()
	material_flash.shader = shader_flash
	material_flash.set_shader_parameter(
		"intensidade", 0.0
	)
	material_flash.set_shader_parameter(
		"cor_flash", cor_flash
	)

	animacao.material = material_flash


func _ativar_flash() -> void:
	if tween_flash:
		tween_flash.kill()

	material_flash.set_shader_parameter(
		"intensidade", 0.9
	)

	tween_flash = create_tween()

	tween_flash.tween_method(
		_definir_intensidade_flash,
		0.9,
		0.0,
		tempo_flash
	)


func _definir_intensidade_flash(valor: float) -> void:
	material_flash.set_shader_parameter(
		"intensidade", valor
	)


func _criar_sangue(posicao: Vector2, sentido: float) -> void:
	preload("res://sangue_impacto.gd").emitir(
		self, posicao, Vector2(sentido, -0.35), cor_sangue, quantidade_sangue
	)

func _efeito_de_impacto() -> void:
	_ativar_flash()

	var sentido := direcao

	# Descobre de qual lado veio o jogador.
	if is_instance_valid(jogador):
		var origem := jogador.global_position

		var forma_jogador := jogador.get_node_or_null(
			"CollisionShape2D"
		) as Node2D

		if forma_jogador:
			origem = forma_jogador.global_position

		var diferenca := (
			corpo.global_position.x - origem.x
		)

		if absf(diferenca) > 1.0:
			sentido = signf(diferenca)

	# Ponto aproximado de impacto no corpo.
	var ponto := corpo.global_position + Vector2(
		-sentido * 12.0,
		0.0
	)

	# Adia a criação para fora do processamento
	# de colisões da física.
	call_deferred(
		"_criar_sangue",
		ponto,
		sentido
	)


# MOVIMENTO E INTELIGÊNCIA DO LOBISOMEM

func _jogador_ativo() -> bool:
	if not is_instance_valid(jogador):
		jogador = get_node_or_null(
			"../Jogador"
		) as Node2D

	if not is_instance_valid(jogador):
		return false

	return jogador.get("morto") == false


func _physics_process(delta: float) -> void:
	if estado == Estado.MORTE:
		velocity.x = 0.0

		if not is_on_floor():
			velocity.y += gravidade * delta
		else:
			velocity.y = 0.0

		_mover_com_poeira(delta)
		return

	recarga_ataque = maxf(
		recarga_ataque - delta, 0.0
	)

	recarga_pulo = maxf(
		recarga_pulo - delta, 0.0
	)
	tempo_sequencia = maxf(tempo_sequencia - delta, 0.0)
	agressividade_restante = maxf(agressividade_restante - delta, 0.0)
	if tempo_sequencia <= 0.0:
		hits_seguidos = 0

	if not is_on_floor():
		velocity.y += gravidade * delta

	if estado == Estado.EVASAO:
		_processar_evasao(delta)
		return

	if estado == Estado.FUGA_CORRENDO:
		_processar_fuga_correndo(delta)
		return

	if estado == Estado.DEFENSIVA:
		_processar_defensiva(delta)
		return

	# Cancela o ataque se o jogador morrer.
	if not _jogador_ativo():
		if estado == Estado.ATAQUE:
			_definir_hitbox(false)
			atingidos.clear()

			estado = Estado.NORMAL
			velocity.x = 0.0

			_tocar_animacao("run")

	# Verifica a aterrissagem.
	if (
		pulo_em_andamento
		and is_on_floor()
		and velocity.y >= 0.0
	):
		pulo_em_andamento = false
		recarga_pulo = intervalo_pulos

		if estado == Estado.PULO:
			estado = Estado.NORMAL

	_posicionar_hitbox()

	if estado == Estado.DANO:
		velocity.x = 0.0
		_mover_com_poeira(delta)
		return

	# Movimento durante o pulo.
	if estado == Estado.PULO:
		velocity.x = 0.0

		if _jogador_ativo():
			var distancia_frente := (
				_posicao_alvo().x
				- corpo.global_position.x
			) * direcao_pulo

			if distancia_frente > alcance_ataque:
				velocity.x = direcao_pulo * minf(
					velocidade_pulo,
					(
						distancia_frente
						- alcance_ataque
					) / delta
				)

		_mover_com_poeira(delta)
		return

	# Ataque em andamento.
	if estado == Estado.ATAQUE:
		if animacao.animation == &"run_attack":
			velocity.x = 0.0
			if _jogador_ativo():
				var distancia_frente := (_posicao_alvo().x - corpo.global_position.x) * direcao
				if distancia_frente > distancia_parada_correndo:
					velocity.x = direcao * minf(velocidade_ataque_correndo, (distancia_frente - distancia_parada_correndo) / delta)
		else:
			velocity.x = 0.0

		_atualizar_janela_ataque()
		_mover_com_poeira(delta)
		_verificar_impacto_chao()
		return

	# Pausa da patrulha.
	if estado == Estado.PAUSA:
		pausa_restante -= delta
		velocity.x = 0.0

		_tocar_animacao("idle")
		_mover_com_poeira(delta)

		if pausa_restante <= 0.0:
			estado = Estado.NORMAL

		return

	# Perseguição do jogador vivo.
	if _jogador_ativo():
		var distancia := (
			_posicao_alvo() - corpo.global_position
		)

		var distancia_x := absf(distancia.x)

		if distancia.length() <= alcance_visao:
			if distancia_x > 4.0:
				direcao = signf(distancia.x)

			animacao.flip_h = direcao < 0.0

			# Pulo para se aproximar.
			if (
				is_on_floor()
				and distancia_x >= distancia_minima_pulo
				and absf(distancia.y) <= 180.0
				and recarga_pulo <= 0.0
				and animacao.sprite_frames.has_animation("jump")
			):
				_iniciar_pulo()
				_mover_com_poeira(delta)
				return

			# Inicia o ataque no chão antes de encostar no jogador.
			if (
				distancia_x <= alcance_ataque_chao
				and absf(distancia.y) < 80.0
				and is_on_floor()
				and animacao.sprite_frames.has_animation("attack_chão")
			):
				velocity.x = 0.0
				if recarga_ataque <= 0.0:
					_iniciar_ataque(&"attack_chão")
				elif estado == Estado.NORMAL:
					_tocar_animacao("idle")
				_mover_com_poeira(delta)
				return
			# A área à frente detecta o jogador antes do contato dos corpos.
			_atualizar_sensor_ataque()
			if (
				_alvo_no_sensor()
				and absf(distancia.y) < 80.0
				and is_on_floor()
			):
				velocity.x = 0.0

				if recarga_ataque <= 0.0:
					var ataque: StringName = &"run_attack"

					if distancia_x <= alcance_ataque_chao:
						ataque = &"attack_chão"

					if animacao.sprite_frames.has_animation(ataque):
						_iniciar_ataque(ataque)
					else:
						_tocar_animacao("idle")
				else:
					_tocar_animacao("idle")

				_mover_com_poeira(delta)
				return

	# Patrulha.
	var rapidez := velocidade
	if agressividade_restante > 0.0 and _jogador_ativo():
		if _posicao_alvo().distance_to(corpo.global_position) <= alcance_visao:
			rapidez *= multiplicador_agressivo
	velocity.x = direcao * rapidez
	animacao.flip_h = direcao < 0.0

	_posicionar_hitbox()
	_tocar_animacao("run")

	_mover_com_poeira(delta)

	if is_on_wall():
		direcao *= -1.0
		estado = Estado.PAUSA
		pausa_restante = tempo_parado


func _preparar_poeira() -> void:
	var imagem := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var p := Vector2(x - 15.5, y - 15.5) / 15.5
			var borda := maxf(1.0 - p.length(), 0.0)
			var ruido := 0.8 + 0.2 * sin(x * 1.7 + sin(y * 1.3))
			imagem.set_pixel(x, y, Color(1, 1, 1, borda * borda * ruido))
	textura_poeira = ImageTexture.create_from_image(imagem)


func _posicao_poeira() -> Vector2:
	var capsula := corpo.shape as CapsuleShape2D
	if capsula:
		return corpo.to_global(Vector2(0, capsula.height * 0.5))
	return corpo.global_position


func _mover_com_poeira(delta: float) -> void:
	var estava_no_chao := is_on_floor()
	var subindo := velocity.y < 0.0
	var ponto_anterior := _posicao_poeira()
	move_and_slide()
	if not poeira_ativa or estado == Estado.MORTE:
		return

	recarga_poeira = maxf(recarga_poeira - delta, 0.0)
	var no_chao := is_on_floor()
	var movimento := get_real_velocity().x
	var sentido := signf(movimento)
	if sentido == 0.0:
		sentido = direcao

	if estava_no_chao and not no_chao and subindo:
		call_deferred("_criar_poeira", ponto_anterior, Vector2(0, -1), quantidade_salto, 1.3)
	elif not estava_no_chao and no_chao:
		call_deferred("_criar_poeira", _posicao_poeira(), Vector2(0, -1), quantidade_impacto_chao, 1.7)
	elif no_chao and estado in [Estado.NORMAL, Estado.FUGA_CORRENDO, Estado.ATAQUE] and absf(movimento) > 30.0 and recarga_poeira <= 0.0:
		var ponto := _posicao_poeira() + Vector2(-sentido * 12.0, 0)
		call_deferred("_criar_poeira", ponto, Vector2(-sentido, -0.35), quantidade_corrida, 0.9)
		recarga_poeira = intervalo_poeira_corrida


func _criar_poeira(posicao: Vector2, sentido: Vector2, quantidade: int, intensidade: float) -> void:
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
	po.lifetime = 0.65
	po.texture = textura_poeira
	po.direction = sentido.normalized()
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


func _iniciar_evasao() -> void:
	agressividade_restante = 0.0
	hits_seguidos = 0
	tempo_sequencia = 0.0
	_definir_hitbox(false)
	atingidos.clear()
	pulo_em_andamento = false
	estado = Estado.EVASAO
	tempo_evasao = 0.0
	origem_evasao_x = global_position.x

	# Mantém o rosto voltado para o jogador durante o salto para trás.
	if _jogador_ativo():
		var diferenca := _posicao_alvo().x - corpo.global_position.x
		if absf(diferenca) > 1.0:
			direcao = signf(diferenca)
	direcao_evasao = -direcao
	animacao.flip_h = direcao < 0.0
	velocity.y = -forca_evasao
	velocity.x = direcao_evasao * velocidade_evasao
	if animacao.sprite_frames.has_animation("jump"):
		animacao.stop()
		animacao.play("jump")
	else:
		_tocar_animacao("idle")


func _processar_evasao(delta: float) -> void:
	tempo_evasao += delta
	var percorrido := absf(global_position.x - origem_evasao_x)
	var restante := maxf(distancia_evasao - percorrido, 0.0)
	velocity.x = direcao_evasao * minf(velocidade_evasao, restante / delta)
	if is_on_wall():
		velocity.x = 0.0
	_mover_com_poeira(delta)

	if tempo_evasao >= 0.15 and is_on_floor():
		velocity.x = 0.0
		if _jogador_ativo():
			_iniciar_fuga_correndo()
		else:
			estado = Estado.NORMAL


func _piso_para_recuo(sentido: float) -> bool:
	var inicio := corpo.global_position + Vector2(sentido * 40.0, 0.0)
	var fim := inicio + Vector2(0.0, 110.0)
	var raio := PhysicsRayQueryParameters2D.create(inicio, fim, collision_mask & ~2, [get_rid()])
	return not get_world_2d().direct_space_state.intersect_ray(raio).is_empty()


func _iniciar_fuga_correndo() -> void:
	if not _jogador_ativo():
		estado = Estado.NORMAL
		return
	estado = Estado.FUGA_CORRENDO
	origem_fuga_x = global_position.x
	tempo_fuga = 0.0
	# A direção continua sendo a do salto para trás.
	animacao.flip_h = direcao_evasao < 0.0
	animacao.play("run", multiplicador_corrida_fuga)


func _processar_fuga_correndo(delta: float) -> void:
	tempo_fuga += delta
	var percorrido := absf(global_position.x - origem_fuga_x)
	var restante := maxf(distancia_corrida_fuga - percorrido, 0.0)
	var terminou := (
		not _jogador_ativo()
		or restante <= 1.0
		or tempo_fuga >= tempo_max_corrida_fuga
		or is_on_wall()
		or not is_on_floor()
		or not _piso_para_recuo(direcao_evasao)
	)
	if terminou:
		_iniciar_observacao()
		_mover_com_poeira(delta)
		return

	var rapidez := velocidade * multiplicador_corrida_fuga
	velocity.x = direcao_evasao * minf(rapidez, restante / delta)
	animacao.flip_h = direcao_evasao < 0.0
	if animacao.animation != &"run" or not animacao.is_playing():
		animacao.play("run", multiplicador_corrida_fuga)
	_mover_com_poeira(delta)


func _iniciar_observacao() -> void:
	velocity.x = 0.0
	if not _jogador_ativo():
		estado = Estado.NORMAL
		animacao.play("run", 1.0)
		return
	estado = Estado.DEFENSIVA
	defesa_restante = tempo_defensivo
	var diferenca := _posicao_alvo().x - corpo.global_position.x
	if absf(diferenca) > 1.0:
		direcao = signf(diferenca)
	animacao.flip_h = direcao < 0.0
	animacao.play("idle", 1.0)


func _processar_defensiva(delta: float) -> void:
	defesa_restante -= delta
	velocity.x = 0.0
	if not _jogador_ativo() or defesa_restante <= 0.0:
		estado = Estado.NORMAL
		if _jogador_ativo():
			agressividade_restante = tempo_agressivo_retorno
		hits_seguidos = 0
		tempo_sequencia = 0.0
		_mover_com_poeira(delta)
		return
	# Observa o jogador parado e acompanha sua posição com o rosto.
	var diferenca := _posicao_alvo().x - corpo.global_position.x
	if absf(diferenca) > 1.0:
		direcao = signf(diferenca)
	animacao.flip_h = direcao < 0.0
	_tocar_animacao("idle")
	_mover_com_poeira(delta)


func _posicao_alvo() -> Vector2:
	var alvo := jogador.get_node_or_null(
		"CollisionShape2D"
	) as Node2D

	if alvo:
		return alvo.global_position

	return jogador.global_position


func _iniciar_pulo() -> void:
	estado = Estado.PULO
	pulo_em_andamento = true
	direcao_pulo = direcao

	velocity.y = -forca_pulo
	velocity.x = direcao_pulo * velocidade_pulo

	animacao.flip_h = direcao_pulo < 0.0
	animacao.stop()
	animacao.play("jump")


func _iniciar_ataque(nome: StringName) -> void:
	if not _jogador_ativo():
		return

	estado = Estado.ATAQUE
	recarga_ataque = 1.2
	if agressividade_restante > 0.0:
		recarga_ataque = 0.75
	atingidos.clear()

	animacao.stop()
	animacao.play(nome)

	_posicionar_hitbox()
	_atualizar_janela_ataque()

	if nome == &"run_attack":
		velocity.x = direcao * velocidade_ataque_correndo
	else:
		velocity.x = 0.0


func _criar_sensor_ataque() -> void:
	sensor_ataque = Area2D.new()
	sensor_ataque.name = "AlcanceAtaque"
	sensor_ataque.collision_layer = 0
	sensor_ataque.collision_mask = 2
	sensor_ataque.monitoring = true
	sensor_ataque.visible = false
	add_child(sensor_ataque)

	forma_sensor = CollisionShape2D.new()
	retangulo_sensor = RectangleShape2D.new()
	retangulo_sensor.size = Vector2(maxf(alcance_ataque, 1.0), altura_sensor)
	forma_sensor.shape = retangulo_sensor
	forma_sensor.visible = false
	sensor_ataque.add_child(forma_sensor)
	_atualizar_sensor_ataque()


func _atualizar_sensor_ataque() -> void:
	var tamanho := Vector2(maxf(alcance_ataque, 1.0), altura_sensor)
	if retangulo_sensor.size != tamanho:
		retangulo_sensor.size = tamanho
	# O retângulo começa no centro do corpo e se estende à frente.
	sensor_ataque.position = corpo.position + Vector2(
		direcao * retangulo_sensor.size.x * 0.5, 0.0
	)


func _alvo_no_sensor() -> bool:
	if not _jogador_ativo() or not is_inside_tree():
		return false

	# Consulta a posição atual da área, sem esperar o próximo sinal de colisão.
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = retangulo_sensor
	consulta.transform = forma_sensor.global_transform
	consulta.collision_mask = 2
	consulta.exclude = [get_rid()]
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = false
	for resultado in get_world_2d().direct_space_state.intersect_shape(consulta, 32):
		if resultado["collider"] == jogador:
			return true
	return false


func _posicionar_hitbox() -> void:
	if estado == Estado.ATAQUE and animacao.animation == &"attack_chão":
		# A área cobre o corpo e se estende até a frente do golpe.
		var frente := maxf(distancia_hitbox_chao + 10.0, 1.0)
		var tras := margem_tras_chao
		var tamanho := Vector2(frente + tras, altura_area_chao)
		if forma_area_chao.size != tamanho:
			forma_area_chao.size = tamanho
		if forma_hitbox.shape != forma_area_chao:
			forma_hitbox.shape = forma_area_chao
		forma_hitbox.position = Vector2.ZERO
		hitbox.position = corpo.position + Vector2(
			direcao * (frente - tras) * 0.5, altura_hitbox
		)
		return

	if forma_hitbox.shape != forma_ataque_original:
		forma_hitbox.shape = forma_ataque_original
	forma_hitbox.position = posicao_forma_original
	hitbox.position = corpo.position + Vector2(
		direcao * distancia_hitbox,
		altura_hitbox
	)


func _verificar_impacto_chao() -> void:
	if (
		estado != Estado.ATAQUE
		or animacao.animation != &"attack_chão"
		or not hitbox_ativa
		or not _jogador_ativo()
	):
		return

	# Também detecta quem já estava dentro da área ao começar o golpe.
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma_area_chao
	consulta.transform = forma_hitbox.global_transform
	consulta.collision_mask = 2
	consulta.exclude = [get_rid()]
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = false
	for resultado in get_world_2d().direct_space_state.intersect_shape(consulta, 32):
		var alvo := resultado["collider"] as Node2D
		if alvo == jogador:
			_ao_atingir_corpo(alvo)


func _atualizar_janela_ataque() -> void:
	var ativa := false

	if estado == Estado.ATAQUE:
		if animacao.animation == &"run_attack":
			ativa = (
				animacao.frame >= inicio_run
				and animacao.frame <= fim_run
			)

		elif animacao.animation == &"attack_chão":
			ativa = (
				animacao.frame >= inicio_chao
				and animacao.frame <= fim_chao
			)

	_definir_hitbox(ativa)


func _definir_hitbox(ativa: bool) -> void:
	if hitbox_ativa == ativa:
		return

	hitbox_ativa = ativa

	hitbox.set_deferred("monitoring", ativa)
	forma_hitbox.set_deferred("disabled", not ativa)


func _ao_atingir_corpo(alvo: Node2D) -> void:
	if not _jogador_ativo():
		return

	if not hitbox_ativa or estado != Estado.ATAQUE:
		return

	if alvo != jogador or alvo in atingidos:
		return

	if alvo.has_method("receber_dano"):
		atingidos.append(alvo)

		alvo.call(
			"receber_dano",
			dano_ataque,
			corpo.global_position
		)


func _ao_ataque_entrar(alvo: Node2D) -> void:
	if alvo == self:
		receber_dano()


# DANO E MORTE

func receber_dano() -> void:
	if estado == Estado.MORTE:
		return

	var vida_anterior := vida_atual
	vida_atual = maxi(
		vida_atual - dano_por_golpe, 0
	)
	var dano_real := vida_anterior - vida_atual
	if dano_real <= 0:
		return

	print(
		"Vida do lobisomem: ",
		vida_atual,
		"/",
		vida_maxima
	)

	# NOVO: sangue e flash a cada dano.
	_efeito_de_impacto()
	if mostrar_dano:
		call_deferred("_mostrar_numero", corpo.global_position, dano_real)
	_pausa_de_impacto()

	if vida_atual <= 0:
		_morrer()
		return

	# Durante o recuo ainda recebe dano, mas conclui a evasão.
	if estado in [Estado.EVASAO, Estado.FUGA_CORRENDO, Estado.DEFENSIVA]:
		return

	if _jogador_ativo():
		hits_seguidos += 1
		tempo_sequencia = janela_sequencia
		if hits_seguidos >= hits_para_evadir:
			_iniciar_evasao()
			return
	else:
		hits_seguidos = 0
		tempo_sequencia = 0.0

	estado = Estado.DANO
	velocity.x = 0.0

	_definir_hitbox(false)

	animacao.stop()
	animacao.play("hurt")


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
	numero.add_theme_color_override("font_color", Color("#f4d7a1"))
	numero.add_theme_color_override("font_outline_color", Color("#350b10"))
	numero.add_theme_constant_override("outline_size", 5)
	numero.z_index = 100

	fase.add_child(numero)
	numero.size = Vector2(100, 40)
	numero.global_position = posicao + Vector2(-50 + randf_range(-12, 12), -55)

	var inicio := numero.global_position
	var anim := numero.create_tween()
	anim.tween_property(numero, "global_position", inicio + Vector2(0, -55), 0.7)
	anim.parallel().tween_property(numero, "modulate:a", 0.0, 0.4).set_delay(0.3)
	anim.tween_callback(numero.queue_free)


func _pausa_de_impacto() -> void:
	if duracao_pausa <= 0.0 or pausa_impacto_ativa:
		return

	pausa_impacto_ativa = true
	controla_pausa = true
	escala_anterior = Engine.time_scale
	Engine.time_scale = minf(escala_anterior, 0.08)

	# O temporizador usa tempo real para a pausa sempre terminar.
	await get_tree().create_timer(duracao_pausa, true, false, true).timeout
	_restaurar_tempo()


func _restaurar_tempo() -> void:
	if controla_pausa:
		Engine.time_scale = escala_anterior
		controla_pausa = false
		pausa_impacto_ativa = false


func _exit_tree() -> void:
	_restaurar_tempo()


func _morrer() -> void:
	estado = Estado.MORTE

	velocity.x = 0.0
	pulo_em_andamento = false

	_definir_hitbox(false)

	set_deferred("collision_layer", 0)

	animacao.stop()

	if animacao.sprite_frames.has_animation("dead"):
		animacao.play("dead")
	else:
		push_warning(
			"A animação dead do lobisomem está ausente."
		)


func _ao_terminar_animacao() -> void:
	if estado == Estado.MORTE:
		return

	if estado == Estado.DANO:
		if animacao.animation == &"hurt":
			if pulo_em_andamento and not is_on_floor():
				estado = Estado.PULO
				animacao.play("jump")
			else:
				estado = Estado.NORMAL

	elif estado == Estado.ATAQUE:
		if animacao.animation in [
			&"run_attack",
			&"attack_chão"
		]:
			_definir_hitbox(false)
			estado = Estado.NORMAL


func _tocar_animacao(nome: StringName) -> void:
	if (
		animacao.animation != nome
		or not animacao.is_playing()
	):
		animacao.play(nome)
