extends Node
## Settings (autoload): opções do jogador — volumes, sensibilidade, câmera, tela cheia,
## qualidade gráfica e língua.
## Salvas em user://settings.cfg. Carrega depois do AudioManager (que cria os buses).

signal changed

const PATH := "user://settings.cfg"
## Volume base de cada bus (o AudioManager mixa assim); o slider soma em cima disso.
const BUS_BASE_DB := {"Music": -10.0, "Ambience": -8.0, "Voice": -3.0, "SFX": 0.0}

var master := 0.8
var music := 0.8
var effects := 0.9
## Multiplicador da sensibilidade padrão do PlayerController.
var mouse := 1.0
var fullscreen := false
## Qualidade gráfica: 0 baixa, 1 média, 2 alta.
var quality := 2
## Língua: "" segue o sistema; senão um código de Loc.LANGUAGES.
var language := ""
## Câmera: inverter o eixo vertical, campo de visão (graus) e força do balanço/tremor (0..1).
var invert_y := false
var fov := 78.0
var shake := 1.0
## Multiplicador da sensibilidade do analógico direito.
var stick := 1.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var testing := args.has("--autotest") or args.has("--bench") or args.has("--gallery")
	var cfg := ConfigFile.new()
	if not testing and cfg.load(PATH) == OK:
		master = clampf(cfg.get_value("audio", "master", master), 0.0, 1.0)
		music = clampf(cfg.get_value("audio", "music", music), 0.0, 1.0)
		effects = clampf(cfg.get_value("audio", "effects", effects), 0.0, 1.0)
		mouse = clampf(cfg.get_value("input", "mouse", mouse), 0.2, 3.0)
		fullscreen = cfg.get_value("video", "fullscreen", fullscreen)
		quality = clampi(cfg.get_value("video", "quality", quality), 0, 2)
		language = cfg.get_value("general", "language", language)
		invert_y = cfg.get_value("input", "invert_y", invert_y)
		stick = clampf(cfg.get_value("input", "stick", stick), 0.2, 3.0)
		fov = clampf(cfg.get_value("video", "fov", fov), 60.0, 100.0)
		shake = clampf(cfg.get_value("video", "shake", shake), 0.0, 1.0)
	for a in args:
		if a.begins_with("--lang="):
			language = a.trim_prefix("--lang=")
	# os testes conferem textos em português
	Loc.apply(language if not testing or language != "" else "pt_BR")
	apply()
	# o GameManager carrega antes e aplicou o padrão; agora vale o que estava salvo
	GameManager.apply_quality()


func apply() -> void:
	_set_bus("Master", 0.0, master)
	_set_bus("Music", BUS_BASE_DB.Music, music)
	for bus: String in ["Ambience", "Voice", "SFX"]:
		_set_bus(bus, BUS_BASE_DB[bus], effects)
	if not OS.get_cmdline_user_args().has("--autotest"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode and DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(mode)
	changed.emit()


## Renderizador: o padrão é Forward+ (cai sozinho para OpenGL se a placa não tiver
## Vulkan/D3D12); "compatível" força o OpenGL. Fica num arquivo que o Godot lê ao abrir
## (application/config/project_settings_override), então vale no próximo início.
const RENDER_PATH := "user://render.cfg"


func renderer_compat() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(RENDER_PATH) == OK and cfg.get_value("rendering", "renderer/rendering_method", "") == "gl_compatibility"


func set_renderer_compat(compat: bool) -> void:
	if compat:
		var cfg := ConfigFile.new()
		cfg.set_value("rendering", "renderer/rendering_method", "gl_compatibility")
		cfg.save(RENDER_PATH)
	elif FileAccess.file_exists(RENDER_PATH):
		DirAccess.remove_absolute(RENDER_PATH)


func set_language(lang: String) -> void:
	language = lang
	Loc.apply(lang)
	changed.emit()


func save() -> void:
	apply()
	var cfg := ConfigFile.new()
	cfg.load(PATH)  # preserva o que outros sistemas guardam aqui (teclas do Controls)
	cfg.set_value("audio", "master", master)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "effects", effects)
	cfg.set_value("input", "mouse", mouse)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("general", "language", language)
	cfg.set_value("input", "invert_y", invert_y)
	cfg.set_value("input", "stick", stick)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "shake", shake)
	cfg.save(PATH)


func _set_bus(bus: String, base_db: float, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, base_db + linear_to_db(maxf(linear, 0.001)))
