class_name GameAudio
extends Node
## Central audio for Crimson Vesper: a two-deck score that crossfades between
## the title, shuffled exploration playlist, combat and character-menu themes,
## a pool of positional one-shots
## for sword swings, footsteps, claws and impacts (capped at their authored dB
## so a close camera never amplifies them), a flat non-positional roll
## voice, and non-positional UI blips (hover and confirm each on their own
## voice so a hover never cuts a confirm chime short). Volumes are split across
## the Master / Music / Sound buses and the player's choices are saved to
## user://audio_settings.cfg.

const MUSIC_TITLE: AudioStream = preload("res://assets/music/castle3_song.ogg")
const MUSIC_EXPLORE: AudioStream = preload("res://assets/music/castle1_song.ogg")
const MUSIC_GOTHIC_GRITTY_1: AudioStream = preload("res://assets/music/gothic_gritty1.mp3")
const MUSIC_GOTHIC_GRITTY_2: AudioStream = preload("res://assets/music/gothic_gritty2.mp3")
const MUSIC_COMBAT: AudioStream = preload("res://assets/music/castle2_song.ogg")
const MUSIC_CHARACTER: AudioStream = preload("res://assets/music/character_menu.ogg")
## Exploration plays these in shuffled order, advancing when a track nears its end.
const EXPLORE_TRACKS: Array = [MUSIC_EXPLORE, MUSIC_GOTHIC_GRITTY_1, MUSIC_GOTHIC_GRITTY_2]

const SFX_ATTACKS: Array = [
	preload("res://assets/sfx/attack1.ogg"),
	preload("res://assets/sfx/attack2.ogg"),
	preload("res://assets/sfx/attack3.ogg"),
	preload("res://assets/sfx/attack4.ogg"),
]
const SFX_DASH: AudioStream = preload("res://assets/sfx/dash.ogg")
const SFX_BULLET_IMPACT: AudioStream = preload("res://assets/sfx/bullet_impact.ogg")
const SFX_ENEMY_HIT: AudioStream = preload("res://assets/sfx/enemyHit.ogg")
const SFX_FOOTSTEP: AudioStream = preload("res://assets/sfx/footstep.ogg")
const SFX_UI_HOVER: AudioStream = preload("res://assets/sfx/ui_menu_hover.ogg")
const SFX_UI_CONFIRM: AudioStream = preload("res://assets/sfx/ui_menu_confirm.ogg")
const SFX_CLOCK_TICK: AudioStream = preload("res://assets/sfx/clock_tick.ogg")
const SFX_TALENT_HOVER: AudioStream = preload("res://assets/sfx/talent_hover.ogg")
const SFX_TALENT_HIT: AudioStream = preload("res://assets/sfx/talent_hit.ogg")

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SOUND := "Sound"
const SETTINGS_PATH := "user://audio_settings.cfg"

const TITLE_DB := -23.0
const EXPLORE_DB := -20.0
const COMBAT_DB := -20.0
const CHARACTER_DB := -20.0
const MUSIC_FADE := 1.4
const SILENT_DB := -60.0
const SFX_VOICES := 12

# Per-sound levels in dB, applied on top of the Sound bus volume. To make a
# sound quieter by N dB, lower its constant by N here (e.g. FOOTSTEP_WALK_DB
# from -7.0 to -12.0 makes walking footfalls 5 dB softer).
const ATTACK_DB := -10.0
const ENEMY_HIT_DB := -10.0
const HURT_DB := -6.0
const ENEMY_SWING_DB := -6.0
const GHOST_DEATH_DB := -5.0
const DODGE_DB := -15.0
const FOOTSTEP_WALK_DB := -10.0
const FOOTSTEP_SPRINT_DB := -9.0
const UI_HOVER_DB := -20.0
const UI_CONFIRM_DB := -15.0
const CLOCK_TICK_DB := -15.0
const TALENT_HOVER_DB := -30.0
const TALENT_HIT_DB := -25.0
const HANDGUN_DB := -7.0
const HANDGUN_EMPTY_DB := -18.0
const BREAK_DB := -8.0

var _deck: Array[AudioStreamPlayer] = []
var _active_deck := 0
var _music_mode := ""
var _music_before_character := ""
var _music_tween: Tween
var _explore_bag: Array = []
var _explore_current: AudioStream = null

var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice := 0
var _ui_hover_voice: AudioStreamPlayer
var _ui_confirm_voice: AudioStreamPlayer
var _clock_tick_voice: AudioStreamPlayer
var _talent_hover_voice: AudioStreamPlayer
var _talent_hit_voice: AudioStreamPlayer
var _dodge_voice: AudioStreamPlayer
var _break_voice: AudioStreamPlayer
var _step_flip := 0

## Linear 0..1 volumes per bus, persisted in user://audio_settings.cfg.
var volumes := {BUS_MASTER: 1.0, BUS_MUSIC: 1.0, BUS_SOUND: 1.0}

## Resource paths of every one-shot fired this run (read by the self-tests).
var play_log: Array = []
## Resource paths of every menu blip fired this run (read by `--menutest`).
var ui_play_log: Array = []


func _ready() -> void:
	# Music and menu sounds must keep playing while the scene tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_audio")
	_ensure_buses()

	for stream in [MUSIC_TITLE, MUSIC_COMBAT, MUSIC_CHARACTER]:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
	# Exploration tracks hand off to the next shuffled track near their end.
	for stream in EXPLORE_TRACKS:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = false
		elif stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = false

	for i in range(2):
		var deck := AudioStreamPlayer.new()
		deck.name = "MusicDeck%d" % i
		deck.bus = &"Music"
		deck.volume_db = SILENT_DB
		deck.finished.connect(_on_music_deck_finished.bind(deck))
		add_child(deck)
		_deck.append(deck)

	for i in range(SFX_VOICES):
		var voice := AudioStreamPlayer3D.new()
		voice.name = "SfxVoice%d" % i
		voice.bus = &"Sound"
		voice.unit_size = 7.0
		voice.max_distance = 55.0
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.panning_strength = 0.85
		add_child(voice)
		_voices.append(voice)

	_ui_hover_voice = _make_flat_voice("UiHoverVoice")
	_ui_confirm_voice = _make_flat_voice("UiConfirmVoice")
	_clock_tick_voice = _make_flat_voice("ClockTickVoice")
	_talent_hover_voice = _make_flat_voice("TalentHoverVoice")
	_talent_hit_voice = _make_flat_voice("TalentHitVoice")
	_dodge_voice = _make_flat_voice("DodgeVoice")
	_break_voice = _make_flat_voice("BreakVoice")

	_load_volumes()


## Non-positional Sound-bus voice for sounds that must play at a flat dB.
func _make_flat_voice(voice_name: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.name = voice_name
	voice.bus = &"Sound"
	add_child(voice)
	return voice


# ---------------------------------------------------------------------------
# Buses and volume settings
# ---------------------------------------------------------------------------

## The buses normally come from default_bus_layout.tres (Master > Music, Sound);
## create them at runtime if the project was launched without that layout.
func _ensure_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SOUND]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, BUS_MASTER)


func _load_volumes() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	for bus_name in volumes.keys():
		var v := 1.0
		if err == OK:
			v = float(cfg.get_value("volumes", bus_name, 1.0))
		volumes[bus_name] = clampf(v, 0.0, 1.0)
		_apply_volume(bus_name)


func _save_volumes() -> void:
	var cfg := ConfigFile.new()
	for bus_name in volumes.keys():
		cfg.set_value("volumes", bus_name, float(volumes[bus_name]))
	cfg.save(SETTINGS_PATH)


func _apply_volume(bus_name: String) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var v: float = float(volumes[bus_name])
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(idx, v <= 0.001)


## Sets a bus volume from a linear 0..1 value, applies it immediately and saves.
func set_volume(bus_name: String, linear: float) -> void:
	if not volumes.has(bus_name):
		return
	volumes[bus_name] = clampf(linear, 0.0, 1.0)
	_apply_volume(bus_name)
	_save_volumes()


func get_volume(bus_name: String) -> float:
	return float(volumes.get(bus_name, 1.0))


# ---------------------------------------------------------------------------
# Score
# ---------------------------------------------------------------------------

## Crossfades into the combat theme while `active`, otherwise the exploration
## theme. Safe to call every frame: only an actual change starts a new fade.
func set_combat(active: bool) -> void:
	_set_music("combat" if active else "explore")


func play_title_music() -> void:
	_set_music("title")


func play_explore_music() -> void:
	_set_music("explore")


## Switches the score to the character menu theme, remembering whatever was
## playing (exploration, combat, ...) so closing the menu restores it.
func play_character_menu_music() -> void:
	if _music_mode == "character":
		return
	_music_before_character = _music_mode
	_set_music("character")


## Leaves the character menu theme and resumes the score that preceded it.
func stop_character_menu_music() -> void:
	if _music_mode != "character":
		return
	var previous := _music_before_character
	_music_before_character = ""
	if previous == "" or previous == "character":
		previous = "explore"
	if previous == "explore" and _explore_current != null:
		_set_music_enabled("explore", true)
	else:
		_set_music(previous)


func _set_music(mode: String) -> void:
	_set_music_enabled(mode, false)


func _set_music_enabled(mode: String, resume_explore_current: bool) -> void:
	if mode == _music_mode:
		return
	_music_mode = mode
	match mode:
		"title":
			_crossfade(MUSIC_TITLE, TITLE_DB)
		"combat":
			_crossfade(MUSIC_COMBAT, COMBAT_DB)
		"character":
			_crossfade(MUSIC_CHARACTER, CHARACTER_DB)
		_:
			var track := _explore_current
			if track == null or not resume_explore_current:
				track = _next_explore_track()
			_crossfade(track, EXPLORE_DB)


## Draws the next exploration track from a shuffled bag: every track plays once
## per cycle in random order, with no immediate repeat at a cycle boundary.
func _next_explore_track() -> AudioStream:
	if EXPLORE_TRACKS.is_empty():
		return MUSIC_EXPLORE
	if _explore_bag.is_empty():
		var refill: Array = EXPLORE_TRACKS.duplicate()
		refill.shuffle()
		if _explore_current != null and refill.size() > 1 and refill[0] == _explore_current:
			var swap_idx := randi_range(1, refill.size() - 1)
			var first = refill[0]
			refill[0] = refill[swap_idx]
			refill[swap_idx] = first
		_explore_bag = refill
	_explore_current = _explore_bag.pop_front()
	return _explore_current


## Crossfades to the next shuffled exploration track.
func _advance_explore() -> void:
	if _music_mode != "explore":
		return
	_crossfade(_next_explore_track(), EXPLORE_DB)


## Runs while the tree is paused (process_mode ALWAYS): starts the next shuffled
## exploration track just before the current one ends, keeping the crossfade
## continuous. The deck's `finished` signal is a fallback if a track ends early.
func _process(_delta: float) -> void:
	if _music_mode != "explore":
		return
	var deck: AudioStreamPlayer = _deck[_active_deck]
	if deck.stream == null or not deck.playing:
		return
	var length := deck.stream.get_length()
	if length <= 0.0:
		return
	if deck.get_playback_position() >= maxf(0.0, length - MUSIC_FADE):
		_advance_explore()


func _on_music_deck_finished(deck: AudioStreamPlayer) -> void:
	if deck == _deck[_active_deck]:
		_advance_explore()


func _crossfade(stream: AudioStream, target_db: float) -> void:
	var incoming: AudioStreamPlayer = _deck[1 - _active_deck]
	var outgoing: AudioStreamPlayer = _deck[_active_deck]
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	incoming.stream = stream
	incoming.volume_db = SILENT_DB
	incoming.play()
	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	_music_tween.tween_property(outgoing, "volume_db", SILENT_DB, MUSIC_FADE)
	_music_tween.tween_property(incoming, "volume_db", target_db, MUSIC_FADE)
	_music_tween.chain().tween_callback(outgoing.stop)
	_active_deck = 1 - _active_deck


# ---------------------------------------------------------------------------
# One-shots
# ---------------------------------------------------------------------------

## Sword whoosh for a link of the five-hit chain. Each of the first four links
## has its own sample; the finisher reuses the heaviest one, pitched down.
func play_attack(step: int, world_pos: Vector3) -> void:
	var idx := clampi(step - 1, 0, SFX_ATTACKS.size() - 1)
	var pitch := 1.0 + randf_range(-0.04, 0.04)
	var db := ATTACK_DB
	if step >= SFX_ATTACKS.size():
		pitch *= 0.90
		db += 2.0
	_one_shot(SFX_ATTACKS[idx], world_pos, db, pitch)


func play_enemy_hit(world_pos: Vector3) -> void:
	_one_shot(SFX_ENEMY_HIT, world_pos, ENEMY_HIT_DB, randf_range(0.96, 1.05))


## Enemy break: a layered, weighty shatter - a deep impact thud, the heaviest
## blade sample pitched down into a shattering crack, a second ragged slash and
## a low non-positional bell toll so the break cuts through any fight.
func play_break(world_pos: Vector3) -> void:
	_one_shot(SFX_ENEMY_HIT, world_pos, -1.0, 0.46)
	_one_shot(SFX_ATTACKS[3], world_pos, -2.5, 0.40)
	_one_shot(SFX_ATTACKS[2], world_pos, -6.0, 0.52)
	_flat_one_shot(_break_voice, SFX_UI_CONFIRM, BREAK_DB, 0.52)


## Vesper's Wrath wind-up: two bundled blade samples pitched low for a heavy
## gothic whoosh while the camera sweeps in front of the hunter.
func play_ultimate(world_pos: Vector3) -> void:
	_one_shot(SFX_ATTACKS[3], world_pos, ATTACK_DB + 3.0, 0.60)
	_one_shot(SFX_ATTACKS[1], world_pos, ATTACK_DB + 1.0, 0.72)


## The ultimate's ground-slam detonation: the heaviest blade sample pitched
## right down, layered with the impact thud.
func play_ultimate_impact(world_pos: Vector3) -> void:
	_one_shot(SFX_ATTACKS[3], world_pos, -3.0, 0.46)
	_one_shot(SFX_ENEMY_HIT, world_pos, -3.5, 0.58)


## Victorian handgun shot: the dedicated bullet_impact sample.
func play_handgun(world_pos: Vector3) -> void:
	_one_shot(SFX_BULLET_IMPACT, world_pos, HANDGUN_DB, 1.0)


## Dry trigger pull when the handgun cylinder is empty.
func play_handgun_empty(world_pos: Vector3) -> void:
	_one_shot(SFX_UI_HOVER, world_pos, HANDGUN_EMPTY_DB, 0.72)


## The hunter taking a blow: the impact sample pitched down into a body thud.
func play_hurt(world_pos: Vector3) -> void:
	_one_shot(SFX_ENEMY_HIT, world_pos, HURT_DB, 0.72)


## Claw wind-up releasing into the strike. Rake is a light swipe, slam a heavy
## downward blow, so each gets its own pitch.
func play_enemy_swing(world_pos: Vector3, variant: int) -> void:
	var pitch := 0.80 if variant == 0 else 0.66
	_one_shot(SFX_ATTACKS[1] if variant == 0 else SFX_ATTACKS[2], world_pos, ENEMY_SWING_DB, pitch)


func play_ghoul_death(world_pos: Vector3) -> void:
	_one_shot(SFX_ENEMY_HIT, world_pos, GHOST_DEATH_DB, 0.55)
	_one_shot(SFX_ATTACKS[3], world_pos, -4.0, 0.62)


## Dash whoosh as the hunter rolls. Uses the bundled dash sample, played
## non-positionally at the flat DODGE_DB level, so the roll is never attenuated
## or panned by 3D listener distance.
func play_dodge(_world_pos: Vector3 = Vector3.ZERO) -> void:
	_flat_one_shot(_dodge_voice, SFX_DASH, DODGE_DB, 1.0)


## A footfall: left and right alternate pitch for a natural stride, and a
## sprint lands harder and louder than a walk.
func play_footstep(world_pos: Vector3, sprinting: bool) -> void:
	var pitch := (0.94 if _step_flip == 0 else 1.06) * randf_range(0.97, 1.03)
	_step_flip = 1 - _step_flip
	_one_shot(SFX_FOOTSTEP, world_pos, FOOTSTEP_SPRINT_DB if sprinting else FOOTSTEP_WALK_DB, pitch)


func play_ui_hover() -> void:
	_ui_one_shot(_ui_hover_voice, SFX_UI_HOVER, UI_HOVER_DB)


func play_ui_confirm() -> void:
	_ui_one_shot(_ui_confirm_voice, SFX_UI_CONFIRM, UI_CONFIRM_DB)


## Level Up screen interaction tick: plays when queuing / removing a point and
## when Confirm spends the queued points. On its own voice so rapid point
## allocation restarts the tick cleanly without cutting hover or confirm.
func play_clock_tick() -> void:
	_ui_one_shot(_clock_tick_voice, SFX_CLOCK_TICK, CLOCK_TICK_DB)


## Talents page: hovering / keyboard-highlighting a medallion plays its own
## hover sample, and clicking a medallion plays the talent hit sample. Each has
## a dedicated flat voice so a click is never cut off by the hover blip.
func play_talent_hover() -> void:
	_ui_one_shot(_talent_hover_voice, SFX_TALENT_HOVER, TALENT_HOVER_DB)


func play_talent_hit() -> void:
	_ui_one_shot(_talent_hit_voice, SFX_TALENT_HIT, TALENT_HIT_DB)


## Non-positional UI blip on its own voice. Hover, confirm and the level-up
## clock tick never share a player, so hovering another button cannot interrupt
## a confirm chime.
func _ui_one_shot(voice: AudioStreamPlayer, stream: AudioStream, db: float) -> void:
	if voice == null:
		return
	voice.stop()
	voice.stream = stream
	voice.volume_db = db
	voice.pitch_scale = 1.0
	voice.play()
	ui_play_log.append(stream.resource_path)


## Non-positional one-shot at a flat dB on a dedicated voice (the roll). Also
## recorded in play_log so the automated tests can see it fire.
func _flat_one_shot(voice: AudioStreamPlayer, stream: AudioStream, db: float, pitch: float) -> void:
	if voice == null:
		return
	voice.stop()
	voice.stream = stream
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()
	play_log.append(stream.resource_path)


func _one_shot(stream: AudioStream, world_pos: Vector3, db: float, pitch: float) -> void:
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stop()
	voice.stream = stream
	voice.global_position = world_pos
	voice.volume_db = db
	# Cap the 3D attenuation at the authored db. Inverse-distance attenuation
	# boosts sounds as the listener approaches, so a close camera (spring-arm
	# collision, aim stance, ultimate close-up) would otherwise make the same
	# sample much louder. Distance can still fade and pan the voice, but never
	# push it above its normal level.
	voice.max_db = db
	voice.pitch_scale = pitch
	voice.play()
	play_log.append(stream.resource_path)


func _exit_tree() -> void:
	shutdown()


## Stops the score and every voice and releases the streams so the audio server
## holds nothing when the game quits. Call a frame or two before quitting.
func shutdown() -> void:
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	for deck in _deck:
		deck.stop()
		deck.stream = null
	for voice in _voices:
		voice.stop()
		voice.stream = null
	for flat_voice in [_ui_hover_voice, _ui_confirm_voice, _clock_tick_voice, _talent_hover_voice, _talent_hit_voice, _dodge_voice, _break_voice]:
		if flat_voice != null:
			flat_voice.stop()
			flat_voice.stream = null
