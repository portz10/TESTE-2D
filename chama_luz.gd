@tool
extends Node2D

@export_group("Iluminação")
@export var cor_luz: Color = Color("#ff9a42"):
	set(valor):
		cor_luz = valor
		_atualizar_configuracao()
@export_range(20, 600, 1) var raio_luz: float = 180.0:
	set(valor):
		raio_luz = valor
		_atualizar_configuracao()
@export_range(0, 4, 0.05) var intensidade: float = 1.5:
	set(valor):
		intensidade = valor
		_atualizar_configuracao()
@export_range(0, 0.6, 0.01) var oscilacao: float = 0.17

@export_group("Chama")
@export_range(0.25, 4, 0.05) var tamanho_chama: float = 1.0:
	set(valor):
		tamanho_chama = valor
		_atualizar_configuracao()
@export var mostrar_chama: bool = true:
	set(valor):
		mostrar_chama = valor
		_atualizar_configuracao()

var luz: PointLight2D
var fogo: CPUParticles2D
var brasas: CPUParticles2D
var tempo: float = 0.0
var fase: float = 0.0


func _ready() -> void:
	if is_instance_valid(luz):
		return
	fase = fmod(absf(global_position.x * 0.071 + global_position.y * 0.13), 100.0)
	_criar_luz()
	_criar_chama()
	_atualizar_configuracao()


func _process(delta: float) -> void:
	if not is_instance_valid(luz):
		return
	tempo += delta
	var pulso := sin(tempo * 8.1 + fase) * 0.55
	pulso += sin(tempo * 13.7 + fase * 2.0) * 0.30
	pulso += sin(tempo * 3.3 + fase) * 0.15
	luz.energy = intensidade * (1.0 + oscilacao * pulso)


func _criar_luz() -> void:
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color.WHITE)
	gradiente.add_point(0.2, Color(1, 1, 1, 0.78))
	gradiente.add_point(0.55, Color(1, 1, 1, 0.23))
	gradiente.set_color(3, Color(1, 1, 1, 0))
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.width = 256
	textura.height = 256
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	luz = PointLight2D.new()
	luz.texture = textura
	add_child(luz, false, Node.INTERNAL_MODE_BACK)


func _textura_fogo() -> ImageTexture:
	var imagem := Image.create_empty(24, 44, false, Image.FORMAT_RGBA8)
	for y in range(44):
		for x in range(24):
			var v := float(y) / 43.0
			var centro := 11.5 + sin(v * 6.0) * 2.0 * (1.0 - v)
			var largura := maxf(sin(v * PI), 0.0) * (0.35 + 0.65 * v) * 11.0
			var borda := maxf(1.0 - absf(float(x) - centro) / maxf(largura, 0.01), 0.0)
			var alfa := borda * borda * maxf(sin(v * PI), 0.0)
			imagem.set_pixel(x, y, Color(1, 1, 1, alfa))
	return ImageTexture.create_from_image(imagem)


func _criar_chama() -> void:
	fogo = CPUParticles2D.new()
	fogo.texture = _textura_fogo()
	fogo.amount = 48
	fogo.lifetime = 0.65
	fogo.direction = Vector2.UP
	fogo.spread = 13.0
	fogo.gravity = Vector2(9, -18)
	fogo.initial_velocity_min = 22.0
	fogo.initial_velocity_max = 52.0
	fogo.scale_amount_min = 0.55
	fogo.scale_amount_max = 1.2
	fogo.position.y = -7.0
	fogo.z_index = 5
	var cores := Gradient.new()
	cores.set_color(0, Color("#fff2a0"))
	cores.add_point(0.3, Color("#ffae35"))
	cores.add_point(0.7, Color(0.9, 0.22, 0.035, 0.65))
	cores.set_color(3, Color(0.35, 0.04, 0.01, 0.0))
	fogo.color_ramp = cores
	add_child(fogo, false, Node.INTERNAL_MODE_BACK)

	brasas = CPUParticles2D.new()
	brasas.texture = luz.texture
	brasas.amount = 12
	brasas.lifetime = 1.3
	brasas.direction = Vector2.UP
	brasas.spread = 25.0
	brasas.gravity = Vector2(14, -8)
	brasas.initial_velocity_min = 25.0
	brasas.initial_velocity_max = 65.0
	brasas.scale_amount_min = 0.025
	brasas.scale_amount_max = 0.055
	brasas.color = Color("#ffb64f")
	brasas.z_index = 6
	var fade := Gradient.new()
	fade.set_color(1, Color(1, 1, 1, 0))
	brasas.color_ramp = fade
	add_child(brasas, false, Node.INTERNAL_MODE_BACK)


func _atualizar_configuracao() -> void:
	if not is_instance_valid(luz):
		return
	luz.color = cor_luz
	luz.texture_scale = raio_luz * 2.0 / 256.0
	luz.energy = intensidade
	if is_instance_valid(fogo):
		fogo.scale = Vector2.ONE * tamanho_chama
		fogo.emitting = mostrar_chama
	if is_instance_valid(brasas):
		brasas.scale = Vector2.ONE * tamanho_chama
		brasas.emitting = mostrar_chama
