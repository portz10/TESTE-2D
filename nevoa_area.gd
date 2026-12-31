extends Node2D

@export_node_path("Sprite2D") var caminho_chao: NodePath = NodePath("../chaoVisual")
@export_group("Névoa")
@export_range(40, 500, 5) var altura_nevoa: float = 210.0
@export_range(0.0, 0.8, 0.01) var densidade: float = 0.72
@export_range(-40, 40, 0.5) var velocidade: float = 10.0
@export var cor_nevoa: Color = Color("#a6bdc9")
# Coordenada Y local do Sprite2D chaoVisual na altura do piso.
@export var altura_chao_local: float = 365.0
@export var deslocamento_vertical: float = 0.0

var camada: ColorRect
var material_nevoa: ShaderMaterial


func _ready() -> void:
	var chao := get_node_or_null(caminho_chao) as Sprite2D
	if chao == null or chao.texture == null:
		push_warning("Névoa: selecione o Sprite2D chaoVisual em Caminho Chao.")
		return

	var limites := chao.get_rect()
	var esquerda := chao.to_global(Vector2(limites.position.x, altura_chao_local))
	var direita := chao.to_global(Vector2(limites.end.x, altura_chao_local))
	var largura := esquerda.distance_to(direita)

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;

uniform vec4 cor_nevoa : source_color;
uniform float densidade = 0.72;
uniform float velocidade = 10.0;
uniform vec2 tamanho = vec2(2000.0, 210.0);

vec2 gradiente(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yxz + 33.33);
    vec2 g = fract((q.xx + q.yz) * q.zy) * 2.0 - 1.0;
    return g * inversesqrt(max(dot(g, g), 0.0001));
}

float ruido(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f*f*f*(f*(f*6.0-15.0)+10.0);
    float a = dot(gradiente(i), f);
    float b = dot(gradiente(i+vec2(1.0,0.0)), f-vec2(1.0,0.0));
    float c = dot(gradiente(i+vec2(0.0,1.0)), f-vec2(0.0,1.0));
    float d = dot(gradiente(i+vec2(1.0,1.0)), f-vec2(1.0,1.0));
    return mix(mix(a,b,u.x), mix(c,d,u.x),u.y);
}

vec2 girar(vec2 p) {
    return vec2(0.8*p.x - 0.6*p.y, 0.6*p.x + 0.8*p.y);
}

float nuvem(vec2 p) {
    float v = 0.60 * ruido(p);
    p = girar(p) * 2.03 + vec2(7.3, 2.1);
    v += 0.27 * ruido(p);
    p = girar(p) * 2.01 + vec2(3.2, 8.4);
    v += 0.13 * ruido(p);
    return v;
}

void fragment() {
    vec2 p = UV * tamanho * vec2(0.0045, 0.012);
    float t = TIME * velocidade * 0.003;
    p.x -= t;
    vec2 desvio = vec2(ruido(girar(p)*0.8 + vec2(t*0.18, 4.1)),
                       ruido(girar(p)*0.8 + vec2(8.3, -t*0.12)));
    float massa = nuvem(p + desvio * 1.35);
    float camada = nuvem(girar(p*0.72) + vec2(5.7, t*0.12));
    float vapor = smoothstep(-0.32, 0.38, massa*0.72 + camada*0.28);
    float vertical = smoothstep(0.0, 0.32, UV.y) * (1.0-smoothstep(0.60, 1.0, UV.y));
    float laterais = smoothstep(0.0, 0.025, UV.x) * (1.0-smoothstep(0.975, 1.0, UV.x));
    COLOR = vec4(cor_nevoa.rgb, cor_nevoa.a * densidade * vapor * vertical * laterais);
}
"""
	material_nevoa = ShaderMaterial.new()
	material_nevoa.shader = shader
	material_nevoa.set_shader_parameter("cor_nevoa", cor_nevoa)
	material_nevoa.set_shader_parameter("densidade", densidade)
	material_nevoa.set_shader_parameter("velocidade", velocidade)
	material_nevoa.set_shader_parameter("tamanho", Vector2(largura, altura_nevoa))

	camada = ColorRect.new()
	camada.name = "CamadaDeNevoa"
	camada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.material = material_nevoa
	add_child(camada)
	camada.size = Vector2(largura, altura_nevoa)
	camada.position = to_local(esquerda) + Vector2(0, -altura_nevoa * 0.75 + deslocamento_vertical)
