class_name GameAudio
extends Node
## Sound effects and background music. Files live in assets/audio/
## (made by tools/generate_audio.py).

const DIR := "res://assets/audio/"
const SFX_NAMES := ["chop", "mine", "eat", "hurt", "craft", "chime", "splash", "bite", "thunder", "growl", "whistle", "boom"]
const TRACK_NAMES := ["day", "night"]
const AMBIENCE := {"rain": -15.0, "wind": -17.0}   # loops, and how loud they get
const SFX_DB := -11.0      # raise or lower to taste (0 = full volume)
const MUSIC_DB := -19.0
const SILENT_DB := -50.0
const FADE_SECONDS := 2.0
const SFX_VOICES := 4      # how many effects can overlap

var current_track := ""
var last_sfx := ""  # used by the tests

var _sfx := {}     # name -> AudioStream
var _tracks := {}  # name -> looping AudioStreamWAV
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _music: AudioStreamPlayer
var _fade: Tween
var _around := {}  # name -> its player


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # music carries on in the pause menu
	GameSettings.load_once()
	GameSettings.apply_audio()  # also creates the Music and Effects buses
	for sfx_name: String in SFX_NAMES:
		_sfx[sfx_name] = load(DIR + sfx_name + ".wav")
	for track: String in TRACK_NAMES:
		_tracks[track] = _looping(load(DIR + "music_" + track + ".wav"))
	for i in SFX_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = SFX_DB
		voice.bus = "Effects"
		add_child(voice)
		_voices.append(voice)
	for loop: String in AMBIENCE:
		var player := AudioStreamPlayer.new()
		player.stream = _looping(load(DIR + loop + ".wav"))
		player.volume_db = SILENT_DB
		player.bus = "Effects"
		add_child(player)
		_around[loop] = player


## A copy of the stream that repeats forever.
func _looping(source: AudioStreamWAV) -> AudioStreamWAV:
	var stream := source.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


## `pitch` above 1 is higher.
func play(sfx_name: String, pitch: float = 1.0) -> void:
	if not _sfx.has(sfx_name):
		return
	last_sfx = sfx_name
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = _sfx[sfx_name]
	voice.pitch_scale = pitch
	voice.play()


## Rain and wind, from 0 (silent) to 1.
func set_ambience(loop: String, share: float) -> void:
	var player: AudioStreamPlayer = _around[loop]
	if share <= 0.01:
		if player.playing:
			player.stop()
		return
	player.volume_db = lerpf(AMBIENCE[loop] - 18.0, AMBIENCE[loop], sqrt(minf(share, 1.0)))
	if not player.playing:
		player.play()


## Cross-fades to "day" or "night". "" fades to silence.
func play_music(track: String) -> void:
	if track == current_track:
		return
	current_track = track
	if _fade:
		_fade.kill()
	if _music != null:
		# its own tween, so a quick second change can't leave it playing
		var out := create_tween()
		out.tween_property(_music, "volume_db", SILENT_DB, FADE_SECONDS)
		out.tween_callback(_music.queue_free)
		_music = null
	if _tracks.has(track):
		_music = AudioStreamPlayer.new()
		_music.stream = _tracks[track]
		_music.volume_db = SILENT_DB
		_music.bus = "Music"
		add_child(_music)
		_music.play()
		_fade = create_tween()
		_fade.tween_property(_music, "volume_db", MUSIC_DB, FADE_SECONDS)
