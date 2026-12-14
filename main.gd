extends Control

const CTA_URL := "https://example.com/garden-merge"
const SPRITE_HOME := Vector2(30, 30)
const FILLED := Color("f5b942")
const EMPTY := Color("24513e")
const DRAG_THRESHOLD := 12.0
const HINT_IDLE := 2.0
const MERGE_TIME := 0.3
const SHAKE_TIME := 0.28
const TEACH_TIME := 3.0
const SPAWN_DELAY := 0.12
const MIN_TOTAL := 15.0
const LEAN := 34.0

const PAIRS := [
	[Vector2i(0, 0), Vector2i(1, 0)],
	[Vector2i(1, 1), Vector2i(2, 1)],
	[Vector2i(0, 2), Vector2i(1, 2)],
]

@onready var stage: Control = $Stage
@onready var board: Control = $Stage/Board
@onready var coins: Label = $Stage/Hud/CoinsPill/Coins
@onready var callout: Label = $Stage/MergeCallout
@onready var reward: Label = $Stage/Reward
@onready var hint: TextureRect = $Stage/HintHand
@onready var endcard: Control = $Stage/Endcard
@onready var install: Button = $Stage/Footer/Install
@onready var audio: AudioStreamPlayer = $Audio
@onready var steps: Array[Panel] = [
	$Stage/Progress/Step1, $Stage/Progress/Step2, $Stage/Progress/Step3,
]

var tiles: Array[Panel] = []
var merges := 0
var coins_value := 0
var busy := false
var locked := true
var sound_on := false
var idle := 0.0
var started := 0.0
var sounds := {}

var pressed_tile: Panel
var pressed_sprite: TextureRect
var pressed_home := Vector2.ZERO
var pressed_at := Vector2.ZERO
var dragging := false

var hint_tween: Tween
var hint_pulse: Tween
var hint_target: TextureRect
var callout_tween: Tween


func _ready() -> void:
	for row in 3:
		for col in 3:
			tiles.append(board.get_node("Tile_%d_%d" % [row, col]))
	_build_sounds()
	started = Time.get_ticks_msec() / 1000.0
	_run_intro()


func _run_intro() -> void:
	await _spawn_pair(0)
	_lean()
	await get_tree().create_timer(1.4).timeout
	_start_hint(1.0, 0)
	await get_tree().create_timer(TEACH_TIME).timeout
	_stop_hint()
	locked = false
	idle = 0.0


func _process(delta: float) -> void:
	if locked or busy or endcard.visible or merges >= 3 or pressed_sprite != null:
		idle = 0.0
		return
	idle += delta
	if idle >= HINT_IDLE:
		idle = 0.0
		_start_hint(0.55 if merges > 0 else 1.0, merges)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			sound_on = true
			_press(event.position)
		else:
			_release(event.position)
	elif event is InputEventMouseMotion and pressed_sprite != null:
		_drag(event.position)


func _press(point: Vector2) -> void:
	if locked or busy or pressed_tile != null or endcard.visible:
		return
	var tile := _tile_at(point)
	if tile == null:
		return
	var sprite := _sprout(tile)
	if sprite == null or not sprite.visible:
		return
	_stop_hint()
	idle = 0.0
	pressed_tile = tile
	pressed_sprite = sprite
	pressed_at = point
	pressed_home = sprite.position
	dragging = false
	_nudge(_sprout(_partner(tile)))


func _drag(point: Vector2) -> void:
	var delta := point - pressed_at
	if not dragging:
		if delta.length() < DRAG_THRESHOLD:
			return
		dragging = true
		pressed_sprite.pivot_offset = pressed_sprite.size / 2
		pressed_sprite.scale = Vector2(1.1, 1.1)
		pressed_tile.z_index = 1
	pressed_sprite.position = pressed_home + delta


func _release(point: Vector2) -> void:
	if pressed_sprite == null:
		return
	var tile := pressed_tile
	var target := _tile_at(point) if dragging else _partner(tile)
	var was_dragging := dragging
	_reset_drag()
	if target == null:
		return
	if _same_sprout(tile, target):
		_merge(tile, target)
	elif was_dragging:
		_reject(_sprout(tile), _active(target))


func _reset_drag() -> void:
	if pressed_tile != null:
		pressed_tile.z_index = 0
	if pressed_sprite != null:
		pressed_sprite.position = pressed_home
		pressed_sprite.scale = Vector2.ONE
	pressed_tile = null
	pressed_sprite = null
	dragging = false


func _merge(src: Panel, dst: Panel) -> void:
	var gone := _sprout(src)
	var grown := _sprout(dst)
	if gone == null or grown == null:
		return
	busy = true
	_stop_hint()
	gone.visible = false
	grown.visible = false
	grown.position = SPRITE_HOME
	var bloom := _bloom(dst)
	bloom.visible = true
	_sfx("pop%d" % merges)
	_sfx("coin")
	_show_callout("MERGE!")
	coins_value += 1
	coins.text = str(coins_value)
	merges += 1
	_update_progress()
	_pop(bloom)
	if merges < 3:
		await get_tree().create_timer(SPAWN_DELAY).timeout
		await _spawn_pair(merges)
		busy = false
		idle = 0.0
	else:
		await get_tree().create_timer(MERGE_TIME).timeout
		_run_reward()


func _run_reward() -> void:
	reward.visible = true
	reward.modulate.a = 0.0
	reward.pivot_offset = reward.size / 2
	var fade := create_tween()
	fade.tween_property(reward, "modulate:a", 1.0, 0.25)
	_sfx("chord")
	var delay := 0.0
	for tile in tiles:
		if _active(tile) != null:
			continue
		var bloom := _bloom(tile)
		bloom.visible = true
		bloom.pivot_offset = bloom.size / 2
		bloom.scale = Vector2(0.6, 0.6)
		var t := create_tween()
		t.tween_interval(delay)
		t.tween_property(bloom, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		delay += 0.14
	await get_tree().create_timer(delay + 1.4).timeout
	await _hold_reward()


func _hold_reward() -> void:
	install.pivot_offset = install.size / 2
	var heat := create_tween().set_loops()
	heat.tween_property(reward, "scale", Vector2(1.04, 1.04), 0.7)
	heat.tween_property(reward, "scale", Vector2.ONE, 0.7)
	var cta := create_tween().set_loops()
	cta.tween_property(install, "scale", Vector2(1.05, 1.05), 0.45)
	cta.tween_property(install, "scale", Vector2.ONE, 0.45)
	var elapsed := Time.get_ticks_msec() / 1000.0 - started
	if elapsed < MIN_TOTAL:
		await get_tree().create_timer(MIN_TOTAL - elapsed).timeout
	heat.kill()
	cta.kill()
	reward.scale = Vector2.ONE
	install.scale = Vector2.ONE
	_show_endcard()


func _show_endcard() -> void:
	_stop_hint()
	reward.visible = false
	endcard.visible = true


func _spawn_pair(index: int) -> void:
	var cells: Array = PAIRS[index]
	var tween := create_tween()
	tween.set_parallel(true)
	for cell: Vector2i in cells:
		var sprite := _sprout(_cell(cell))
		if sprite == null:
			continue
		sprite.visible = true
		sprite.pivot_offset = sprite.size / 2
		sprite.scale = Vector2(0.6, 0.6)
		sprite.modulate.a = 0.0
		tween.tween_property(sprite, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(sprite, "modulate:a", 1.0, 0.25)
	await tween.finished


func _lean() -> void:
	var cells: Array = PAIRS[0]
	var left := _sprout(_cell(cells[0]))
	var right := _sprout(_cell(cells[1]))
	if left == null or right == null:
		return
	create_tween().tween_property(left, "position", SPRITE_HOME + Vector2(LEAN, 0), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(right, "position", SPRITE_HOME - Vector2(LEAN, 0), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _start_hint(alpha: float, pair_index: int) -> void:
	_stop_hint()
	if pair_index >= PAIRS.size():
		return
	var cells: Array = PAIRS[pair_index]
	var target := _sprout(_cell(cells[1]))
	var source := _sprout(_cell(cells[0]))
	if target == null or source == null or not target.visible or not source.visible:
		return
	var from := _hand_pos(source)
	hint.visible = true
	hint.modulate.a = alpha
	hint.position = from
	hint_target = target
	hint_tween = create_tween().set_loops()
	hint_tween.tween_property(hint, "position", _hand_pos(target), 0.7).set_trans(Tween.TRANS_SINE)
	hint_tween.tween_interval(0.15)
	hint_tween.tween_property(hint, "position", from, 0.45).set_trans(Tween.TRANS_SINE)
	hint_tween.tween_interval(0.15)
	hint_pulse = create_tween().set_loops()
	hint_pulse.tween_property(target, "scale", Vector2(1.08, 1.08), 0.35)
	hint_pulse.tween_property(target, "scale", Vector2.ONE, 0.35)


func _stop_hint() -> void:
	if hint_tween != null:
		hint_tween.kill()
	if hint_pulse != null:
		hint_pulse.kill()
	if hint_target != null:
		hint_target.scale = Vector2.ONE
	hint_tween = null
	hint_pulse = null
	hint_target = null
	hint.visible = false


func _hand_pos(sprite: TextureRect) -> Vector2:
	var center: Vector2 = sprite.get_global_rect().get_center()
	return stage.get_global_transform().affine_inverse() * center - hint.size * Vector2(0.35, 0.2)


func _pop(sprite: TextureRect) -> Tween:
	sprite.pivot_offset = sprite.size / 2
	sprite.scale = Vector2(0.7, 0.7)
	var t := create_tween()
	t.tween_property(sprite, "scale", Vector2(1.2, 1.2), MERGE_TIME * 0.4)
	t.tween_property(sprite, "scale", Vector2.ONE, MERGE_TIME * 0.6)
	return t


func _reject(first: TextureRect, second: TextureRect) -> void:
	busy = true
	var a := _shake(first)
	var b := _shake(second)
	if a != null:
		await a.finished
	if b != null:
		await b.finished
	busy = false


func _shake(sprite: TextureRect) -> Tween:
	if sprite == null:
		return null
	sprite.pivot_offset = sprite.size / 2
	var home := sprite.position
	var t := create_tween()
	for x: float in [10.0, -10.0, 6.0, -6.0, 0.0]:
		t.tween_property(sprite, "position", home + Vector2(x, 0), SHAKE_TIME / 5.0)
	return t


func _nudge(sprite: TextureRect) -> void:
	if sprite == null:
		return
	sprite.pivot_offset = sprite.size / 2
	var t := create_tween()
	t.tween_property(sprite, "scale", Vector2(1.08, 1.08), 0.15)
	t.tween_property(sprite, "scale", Vector2.ONE, 0.15)


func _show_callout(text: String) -> void:
	callout.text = text
	callout.visible = true
	callout.modulate.a = 1.0
	if callout_tween != null and callout_tween.is_valid():
		callout_tween.kill()
	var t := create_tween()
	t.tween_interval(0.3)
	t.tween_property(callout, "modulate:a", 0.0, 0.35)
	t.finished.connect(func() -> void: callout.visible = false)
	callout_tween = t


func _update_progress() -> void:
	for i in 3:
		steps[i].modulate = FILLED if i < merges else EMPTY


func _build_sounds() -> void:
	sounds = {
		"pop0": _tone([440.0], 0.15, 20.0),
		"pop1": _tone([554.37], 0.15, 20.0),
		"pop2": _tone([659.25], 0.15, 20.0),
		"coin": _tone([1318.51, 1760.0], 0.22, 13.0),
		"chord": _tone([523.25, 659.25, 783.99, 1046.5], 1.1, 3.0),
	}


func _tone(freqs: Array, duration: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var value := 0.0
		for f: float in freqs:
			value += sin(TAU * f * t)
		value = value / freqs.size() * exp(-t * decay) * 0.5
		data.encode_s16(i * 2, int(clamp(value, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream


func _sfx(key: String) -> void:
	if not sound_on or not sounds.has(key):
		return
	audio.stream = sounds[key]
	audio.play()


func _tile_at(point: Vector2) -> Panel:
	for tile in tiles:
		if tile.get_global_rect().has_point(point):
			return tile
	return null


func _cell(cell: Vector2i) -> Panel:
	return tiles[cell.x * 3 + cell.y]


func _sprout(tile: Panel) -> TextureRect:
	if tile == null:
		return null
	return tile.get_node_or_null("Sprout") as TextureRect


func _bloom(tile: Panel) -> TextureRect:
	if tile == null:
		return null
	return tile.get_node_or_null("Bloom") as TextureRect


func _active(tile: Panel) -> TextureRect:
	var bloom := _bloom(tile)
	if bloom != null and bloom.visible:
		return bloom
	var sprout := _sprout(tile)
	if sprout != null and sprout.visible:
		return sprout
	return null


func _same_sprout(a: Panel, b: Panel) -> bool:
	var sa := _sprout(a)
	var sb := _sprout(b)
	if sa == null or sb == null or sa == sb:
		return false
	if not sa.visible or not sb.visible:
		return false
	return sa.texture == sb.texture


func _partner(tile: Panel) -> Panel:
	var idx := tiles.find(tile)
	var row := idx / 3
	var col := idx % 3
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var r := row + step.x
		var c := col + step.y
		if r < 0 or r > 2 or c < 0 or c > 2:
			continue
		var other := tiles[r * 3 + c]
		if _same_sprout(tile, other):
			return other
	return null


func _on_install_pressed() -> void:
	OS.shell_open(CTA_URL)
