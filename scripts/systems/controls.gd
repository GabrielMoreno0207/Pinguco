extends Node
## Controls (autoload): teclas do jogador, controle (gamepad) e nome dos botões nos avisos.
## Cada ação tem UMA tecla/botão de mouse que o jogador pode trocar (gravada em
## user://settings.cfg, seção [keys]) e os botões fixos do controle, criados aqui.
## Também acompanha o último dispositivo usado: os avisos ("[E] Pegar copo") mostram a
## tecla do teclado ou o botão do controle, conforme o que a pessoa está usando.

signal device_changed
signal bindings_changed

const PATH := "user://settings.cfg"

## Ações que aparecem na tela de controles, na ordem, com o nome mostrado.
const REBINDABLE := [
	[&"move_forward", "Andar pra frente"],
	[&"move_back", "Andar pra trás"],
	[&"move_left", "Andar pra esquerda"],
	[&"move_right", "Andar pra direita"],
	[&"interact", "Interagir / servir"],
	[&"discard", "Descartar"],
	[&"sprint", "Correr"],
	[&"pause", "Pausar"],
]

## Botões do controle (layout Xbox; no PlayStation o A é o ✕ e o X é o ▢).
const PAD_BUTTONS := {
	&"interact": [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER],
	&"discard": [JOY_BUTTON_X],
	&"sprint": [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_LEFT_SHOULDER],
	&"pause": [JOY_BUTTON_START],
}
const PAD_AXES := {
	&"move_forward": [JOY_AXIS_LEFT_Y, -1.0], &"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	&"move_left": [JOY_AXIS_LEFT_X, -1.0], &"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"look_up": [JOY_AXIS_RIGHT_Y, -1.0], &"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	&"look_left": [JOY_AXIS_RIGHT_X, -1.0], &"look_right": [JOY_AXIS_RIGHT_X, 1.0],
}
const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_START: "START", JOY_BUTTON_BACK: "SELECT",
}

## Aparelhos que aparecem como "joypad" mas não são controle (volante, pedais, manche):
## ficam de fora, senão o volante parado num canto anda com o personagem sozinho.
const NOT_GAMEPAD := ["wheel", "racing", "pedal", "throttle", "rudder", "flight", "hotas", "joystick", "shifter"]

## true quando o último comando veio do controle.
var using_pad := false
## A tecla/botão de mouse padrão de cada ação (como veio do project.godot).
var _defaults := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for pair in REBINDABLE:
		var ev := primary_event(pair[0])
		if ev:
			_defaults[pair[0]] = ev.duplicate()
	_add_pad_events()
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _add_pad_events())
	var args := OS.get_cmdline_user_args()
	var testing := args.has("--autotest") or args.has("--bench") or args.has("--gallery")
	var cfg := ConfigFile.new()
	if not testing and cfg.load(PATH) == OK and cfg.has_section("keys"):
		for pair in REBINDABLE:
			var ev := _decode(cfg.get_value("keys", String(pair[0]), ""))
			if ev:
				_set_primary(pair[0], ev)


func _input(event: InputEvent) -> void:
	var pad: bool = (event is InputEventJoypadButton and event.pressed) 		or (event is InputEventJoypadMotion and event.axis <= JOY_AXIS_RIGHT_Y and absf(event.axis_value) > 0.5)
	pad = pad and is_gamepad(event.device)
	var kbm: bool = event is InputEventKey or event is InputEventMouseButton \
		or (event is InputEventMouseMotion and event.relative.length() > 2.0)
	if pad and not using_pad:
		using_pad = true
		device_changed.emit()
	elif kbm and using_pad:
		using_pad = false
		device_changed.emit()


## Analógico direito (look_*) como vetor -1..1, já sem a zona morta.
func look_vector() -> Vector2:
	return Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.15)


## A tecla/botão de mouse que o jogador usa para a ação (o primeiro que não é do controle).
func primary_event(action: StringName) -> InputEvent:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			return ev
	return null


## Nome curto para os avisos: "E", "Shift", "Clique", ou o botão do controle.
func key_label(action: StringName) -> String:
	if using_pad:
		var buttons: Array = PAD_BUTTONS.get(action, [])
		if not buttons.is_empty():
			return PAD_NAMES.get(buttons[0], "?")
		if PAD_AXES.has(action):
			return "L"
	var ev := primary_event(action)
	return event_label(ev) if ev else "?"


static func event_label(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
		# mostra a letra do layout do jogador (AZERTY etc.)
		var shown := code
		if ev.physical_keycode != KEY_NONE and DisplayServer.get_name() != "headless":
			shown = DisplayServer.keyboard_get_keycode_from_physical(code)
		match shown:
			KEY_ESCAPE: return "Esc"
			KEY_SPACE: return Loc.t("Espaço")
			KEY_SHIFT: return "Shift"
			KEY_CTRL: return "Ctrl"
			KEY_ALT: return "Alt"
			KEY_TAB: return "Tab"
			KEY_ENTER: return "Enter"
		return OS.get_keycode_string(shown)
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_LEFT: return Loc.t("Clique")
			MOUSE_BUTTON_RIGHT: return Loc.t("Botão direito")
			MOUSE_BUTTON_MIDDLE: return Loc.t("Botão do meio")
		return Loc.t("Mouse %d") % ev.button_index
	return "?"


## As quatro teclas de andar juntas ("WASD").
func help_move() -> String:
	return "%s%s%s%s" % [key_label(&"move_forward"), key_label(&"move_left"), key_label(&"move_back"), key_label(&"move_right")]


## Linha de ajuda com os controles atuais (menu "Como jogar").
func help_line() -> String:
	if using_pad:
		return Loc.t("L andar · R olhar · %s interagir (segure para servir) · %s descartar · %s correr · %s pausar") % [
			key_label(&"interact"), key_label(&"discard"), key_label(&"sprint"), key_label(&"pause")]
	var move := help_move()
	return Loc.t("%s andar · Mouse olhar · %s interagir (segure para servir) · %s descartar · %s correr · %s pausar") % [
		move, key_label(&"interact"), key_label(&"discard"), key_label(&"sprint"), key_label(&"pause")]


## Troca a tecla da ação. Se outra ação usava a mesma tecla, as duas trocam entre si.
func rebind(action: StringName, ev: InputEvent) -> void:
	var old := primary_event(action)
	for pair in REBINDABLE:
		var other: StringName = pair[0]
		if other != action and _same(primary_event(other), ev) and old:
			_set_primary(other, old.duplicate())
	_set_primary(action, ev)
	save()
	bindings_changed.emit()


func reset_defaults() -> void:
	for action: StringName in _defaults:
		_set_primary(action, _defaults[action].duplicate())
	save()
	bindings_changed.emit()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)  # preserva as opções do Settings
	for pair in REBINDABLE:
		cfg.set_value("keys", String(pair[0]), _encode(primary_event(pair[0])))
	cfg.save(PATH)


func _set_primary(action: StringName, ev: InputEvent) -> void:
	var old := primary_event(action)
	if old:
		InputMap.action_erase_event(action, old)
	# a tecla principal vem primeiro; extras do project.godot (ex.: clique no interagir)
	# e os botões do controle continuam
	var rest := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, ev)
	for e in rest:
		InputMap.action_add_event(action, e)


static func is_gamepad(device: int) -> bool:
	var joy_name := Input.get_joy_name(device).to_lower()
	for word: String in NOT_GAMEPAD:
		if joy_name.contains(word):
			return false
	return true


## Botões e analógicos do controle, presos a cada gamepad conectado (um por aparelho,
## para o volante e afins não entrarem). Refeito quando um controle entra ou sai.
func _add_pad_events() -> void:
	var actions: Array = PAD_AXES.keys() + PAD_BUTTONS.keys()
	actions.append_array([&"ui_accept", &"ui_cancel", &"ui_up", &"ui_down", &"ui_left", &"ui_right"])
	for action: StringName in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(action, ev)
	var ui_buttons := {&"ui_accept": [JOY_BUTTON_A], &"ui_cancel": [JOY_BUTTON_B],
		&"ui_up": [JOY_BUTTON_DPAD_UP], &"ui_down": [JOY_BUTTON_DPAD_DOWN],
		&"ui_left": [JOY_BUTTON_DPAD_LEFT], &"ui_right": [JOY_BUTTON_DPAD_RIGHT]}
	var ui_axes := {&"ui_up": [JOY_AXIS_LEFT_Y, -1.0], &"ui_down": [JOY_AXIS_LEFT_Y, 1.0],
		&"ui_left": [JOY_AXIS_LEFT_X, -1.0], &"ui_right": [JOY_AXIS_LEFT_X, 1.0]}
	var axes := PAD_AXES.merged(ui_axes)
	var buttons := PAD_BUTTONS.merged(ui_buttons)
	for device in Input.get_connected_joypads():
		if not is_gamepad(device):
			continue
		for action: StringName in axes:
			var m := InputEventJoypadMotion.new()
			m.device = device
			m.axis = axes[action][0]
			m.axis_value = axes[action][1]
			InputMap.action_add_event(action, m)
		for action: StringName in buttons:
			for b: JoyButton in buttons[action]:
				var e := InputEventJoypadButton.new()
				e.device = device
				e.button_index = b
				InputMap.action_add_event(action, e)


static func _same(a: InputEvent, b: InputEvent) -> bool:
	return a != null and b != null and _encode(a) == _encode(b)


static func _encode(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
		return "key:%d" % code
	if ev is InputEventMouseButton:
		return "mouse:%d" % ev.button_index
	return ""


static func _decode(s: String) -> InputEvent:
	var parts := s.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return null
	if parts[0] == "key":
		var k := InputEventKey.new()
		k.physical_keycode = int(parts[1]) as Key
		return k
	if parts[0] == "mouse":
		var m := InputEventMouseButton.new()
		m.button_index = int(parts[1]) as MouseButton
		return m
	return null
