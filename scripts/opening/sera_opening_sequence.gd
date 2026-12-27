extends Node3D
## The screening has one live stage and no game profile. Only the movie-only
## branch can bypass battle. Interactive re-entry always needs a new encounter.
signal battle_started
signal battle_failed
signal opening_interrupted
signal reunion_started
signal opening_completed
signal opening_problem(reason: String)

const Handoff = preload("res://scripts/opening/sera_opening_handoff.gd")
const Director = preload("res://opening/cinema/director.gd")
const ENCOUNTER := "res://scripts/opening/battle/opening_battle.gd"

var film: Director
var battle: Node3D
var _battle_script: Script
var _snapshot_port := Handoff.new()
var _source := Handoff.Source.NATURAL_END
var _with_battle := false
var _reserves_input: Callable
var _closed := false
var _battle_won := false
var _in_reunion := false

func begin(with_battle: bool, reserves_input: Callable, autoplay := true) -> bool:
    if _closed or is_instance_valid(film):
        return false
    _with_battle = with_battle
    _reserves_input = reserves_input
    if with_battle:
        # A broken/missing encounter must never turn a chosen fight into a
        # free victory, nor prevent a separate movie-only screening.
        _battle_script = load(ENCOUNTER) as Script
        if _battle_script == null or not _battle_script.can_instantiate():
            opening_problem.emit("戦闘を読み込めませんでした")
            return false
    film = Director.new()
    add_child(film)
    if not film.setup({"muted": false, "screening_only": true}):
        var detail := film.setup_error
        if detail.is_empty():
            detail = "映画の初期化に失敗しました"
        opening_problem.emit("映像の準備に失敗しました\n" + detail)
        return false
    film.handoff_requested.connect(_handoff_requested, CONNECT_ONE_SHOT)
    film.epilogue_finished.connect(_epilogue_finished, CONNECT_ONE_SHOT)
    if autoplay:film.play()
    return true

func skip_movie() -> void:
    if _with_battle and not _closed and not _in_reunion and not is_instance_valid(battle):
        _source = Handoff.Source.PLAYER_SKIP
        film.skip()

func _handoff_requested(frame: Dictionary) -> void:
    if _closed:
        return
    if not _with_battle:
        _show_reunion.call_deferred({})
        return
    if not _snapshot_port.arm(frame) or not _snapshot_port.enter(_source, _take_battle):
        push_error(_snapshot_port.last_error)
        opening_problem.emit("戦闘に引き継げませんでした")

func _take_battle(frame: Dictionary) -> bool:
    var actors := film.actors
    var candidate := _battle_script.new() as Node3D
    if not is_instance_valid(candidate):
        return false
    # Configure before entering the tree: no substitute character, training
    # environment, second machine or inventory lookup if a binding is lost.
    var options := {
        "player_transform": frame.sera, "boss_transform": frame.salvage,
        "crate_transform": frame.crate, "camera_transform": frame.camera,
        "camera_fov": frame.camera_fov, "blade_id": frame.blade_id,
        "stage": actors.get("stage"), "reclaimer": actors.get("salvage"),
        "movie_player": actors.get("sera"), "movie_rig": actors.get("rig"),
        "reserves_input": _reserves_input,
    }
    if candidate.call("configure", options) != true:
        candidate.free()
        return false
    add_child(candidate)
    if candidate.call("begin_battle") != true:
        candidate.queue_free()
        return false
    battle = candidate
    battle.connect(&"battle_failed", _receive_failure)
    battle.connect(&"battle_won", _receive_victory, CONNECT_ONE_SHOT)
    battle.connect(&"battle_cancelled", _receive_interrupt, CONNECT_ONE_SHOT)
    film.release_for_battle()
    film.bind_opening_weather(battle)
    battle_started.emit()
    return true

func _receive_failure(_marker: Dictionary) -> void:
    if not _closed and not _battle_won:
        if is_instance_valid(film.music): film.music.end_battle()
        battle_failed.emit()

func retry_battle() -> bool:
    if _closed or _battle_won or not is_instance_valid(battle):
        return false
    if battle.call("retry_battle") != true:
        return false
    if is_instance_valid(film.music): film.music.enter_battle()
    battle_started.emit()
    return true

func _receive_interrupt() -> void:
    if not _closed and not _battle_won:
        opening_interrupted.emit()

func _receive_victory(_marker: Dictionary) -> void:
    if _closed or _battle_won or not is_instance_valid(battle):
        return
    # The live battle alone issues this signal, after HP reaches zero
    # and the reclaimer's final mechanical motion finishes.
    var outro: Dictionary = battle.call("release_to_film")
    if outro.is_empty():
        opening_problem.emit("戦闘後の姿勢を引き継げませんでした")
        return
    _battle_won = true
    _show_reunion(outro)
    battle.queue_free()

func _show_reunion(outro: Dictionary) -> void:
    if _closed or _in_reunion or (_with_battle and not _battle_won):
        return
    _in_reunion = true
    reunion_started.emit()
    film.play_after_battle(outro)

func _epilogue_finished() -> void:
    if not _closed and _in_reunion:
        opening_completed.emit()

func close() -> void:
    if _closed:
        return
    _closed = true
    if is_instance_valid(battle) and not _battle_won:
        battle.call("cancel_battle")
    if is_instance_valid(film):
        film.pause()
