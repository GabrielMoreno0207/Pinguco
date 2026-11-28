class_name CashRegister
extends Interactable
## Caixa registradora da bancada. No fim do turno a féria cai na gaveta; fora do expediente
## o jogador recolhe o dinheiro e abre o caderninho de investimentos.

signal shop_requested

var visual: Node3D
var _drawer: Node3D
var _display: Label3D


func _ready() -> void:
	visual = get_node("Visual") as Node3D
	_drawer = visual.get_node("drawer") as Node3D
	_display = get_node("Display") as Label3D
	highlight_root = visual
	BarProgress.changed.connect(_refresh)
	GameManager.stats_changed.connect(func(_s: Dictionary) -> void: _refresh())
	GameManager.state_changed.connect(func(_s: GameManager.State) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	# no turno mostra a féria correndo; fechado, o que sobrou na gaveta
	var value: int = GameManager.stats.get("money", 0) if GameManager.is_playing() else BarProgress.register_cash
	_display.text = ("%d.00" if Loc.is_en() else "%d,00") % value


func get_prompt(_player: PlayerController) -> String:
	if not GameManager.is_closed():
		return ""
	if BarProgress.register_cash > 0:
		return tr("Recolher %s da gaveta") % GameManager.format_money(BarProgress.register_cash)
	return "Abrir o caderninho de investimentos"


func get_hint(_player: PlayerController) -> String:
	if GameManager.is_playing():
		return "Caixa: a féria sai no fim do turno"
	return ""


func interact(_player: PlayerController) -> void:
	if BarProgress.register_cash > 0:
		var got := BarProgress.collect_register()
		AudioManager.play_at("coin", global_position)
		GameManager.feedback.emit(tr("+%s pro bolso!") % GameManager.format_money(got), &"good", global_position + Vector3(0, 0.4, 0))
		# a gaveta é uma peça do modelo: abre para a frente e fecha
		_drawer.position.z = 0.0
		var tw := create_tween()
		tw.tween_property(_drawer, "position:z", 0.108, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.5)
		tw.tween_property(_drawer, "position:z", 0.0, 0.2)
	else:
		AudioManager.play("ui_click")
		shop_requested.emit()
