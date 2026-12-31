extends CanvasLayer

@export var jogador_path: NodePath = NodePath("../Jogador")
@export var lobisomem_path: NodePath = NodePath("../Lobisomen")

@export_group("Aparência")
@export var fonte_interface: Font
@export var tamanho_fonte: int = 18

@onready var jogador: Node = get_node_or_null(jogador_path)
@onready var lobisomem: Node = get_node_or_null(lobisomem_path)

var barra_jogador: ProgressBar
var barra_lobisomem: ProgressBar
var raiz: Control


func _ready() -> void:
	layer = 100

	raiz = Control.new()
	add_child(raiz)
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE

	barra_jogador = criar_barra(
		"JOGADOR", false, Color("#c93640")
	)

	barra_lobisomem = criar_barra(
		"LOBISOMEM", true, Color("#913ec9")
	)

	atualizar_barras()


func _process(_delta: float) -> void:
	atualizar_barras()


func criar_barra(
	titulo: String,
	direita: bool,
	cor: Color
) -> ProgressBar:

	var caixa := VBoxContainer.new()
	raiz.add_child(caixa)

	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_theme_constant_override("separation", 4)

	if direita:
		caixa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		caixa.offset_left = -304
		caixa.offset_right = -24
	else:
		caixa.set_anchors_preset(Control.PRESET_TOP_LEFT)
		caixa.offset_left = 24
		caixa.offset_right = 304

	caixa.offset_top = 16
	caixa.offset_bottom = 68

	var nome := Label.new()
	caixa.add_child(nome)

	nome.text = titulo

	# Aplica a fonte escolhida no Inspetor.
	if fonte_interface:
		nome.add_theme_font_override("font", fonte_interface)

	nome.add_theme_font_size_override("font_size", tamanho_fonte)
	nome.add_theme_color_override("font_color", Color("#e5d4ac"))
	nome.add_theme_color_override("font_outline_color", Color.BLACK)
	nome.add_theme_constant_override("outline_size", 4)

	if direita:
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var barra := ProgressBar.new()
	caixa.add_child(barra)

	barra.custom_minimum_size = Vector2(280, 18)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.show_percentage = false

	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color("#15151e")
	fundo.border_color = Color("#a89981")
	fundo.set_border_width_all(2)
	fundo.set_corner_radius_all(4)

	var preenchimento := StyleBoxFlat.new()
	preenchimento.bg_color = cor
	preenchimento.set_corner_radius_all(3)

	barra.add_theme_stylebox_override("background", fundo)
	barra.add_theme_stylebox_override("fill", preenchimento)

	return barra


func atualizar_barras() -> void:
	atualizar_vida(barra_jogador, jogador, "JOGADOR")
	atualizar_vida(barra_lobisomem, lobisomem, "LOBISOMEM")


func atualizar_vida(
	barra: ProgressBar,
	personagem: Node,
	titulo: String
) -> void:

	if not is_instance_valid(barra):
		return

	var nome := barra.get_parent().get_child(0) as Label

	if not is_instance_valid(personagem):
		barra.value = 0
		nome.text = titulo
		return

	var vida := int(personagem.get("vida_atual"))
	var vida_max := int(personagem.get("vida_maxima"))

	barra.max_value = maxi(vida_max, 1)
	barra.value = vida

	nome.text = "%s  %d / %d" % [
		titulo, vida, vida_max
	]
