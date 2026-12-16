# Sfx (autoload): small synthesized sounds, so the game ships with no audio files.
# Each sound is a list of notes [frequency, start, length, wave, volume], mixed once into a WAV.
extends Node

const RATE := 22050

var _players: Array = []
var _taps: Array = []
var _happy: Array = []
var _win: AudioStreamWAV
var _streak := 0


func _ready() -> void:
    # closing the window goes through quit_quietly() instead of quitting on the spot
    get_tree().auto_accept_quit = false
    for i in 6:
        var p := AudioStreamPlayer.new()
        add_child(p)
        _players.append(p)
    for i in 4:
        _taps.append(_make([[260.0 * (0.94 + 0.04 * i), 0.0, 0.07, "triangle", 0.18]]))
    for i in 8:
        var up := pow(1.0595, i * 2)
        _happy.append(_make([[784.0 * up, 0.0, 0.18, "sine", 0.12], [988.0 * up, 0.09, 0.22, "sine", 0.12]]))
    var notes: Array = []
    var fs := [523.0, 659.0, 784.0, 1047.0, 1319.0]
    for i in fs.size():
        notes.append([fs[i], i * 0.11, 0.5, "sine", 0.1])
    _win = _make(notes)


func _make(notes: Array) -> AudioStreamWAV:
    var total := 0.0
    for n in notes:
        total = maxf(total, float(n[1]) + float(n[2]))
    var count := int((total + 0.03) * RATE)
    var mix := PackedFloat32Array()
    mix.resize(count)
    for n in notes:
        var f0: float = n[0]
        var start := int(float(n[1]) * RATE)
        var dur: float = n[2]
        var wave: String = n[3]
        var vol: float = n[4]
        var n_len := int(dur * RATE)
        var phase := 0.0
        for i in n_len:
            var t := float(i) / RATE
            var f := f0
            if wave == "triangle":
                f = f0 * pow(0.55, t / dur)
            phase += f / RATE
            var x := phase - floorf(phase)
            var v := 0.0
            if wave == "triangle":
                v = 4.0 * absf(x - 0.5) - 1.0
            else:
                v = sin(TAU * x)
            var env := vol * pow(0.0001 / vol, t / dur)
            if i < 40:
                env *= i / 40.0
            var j := start + i
            if j < count:
                mix[j] += v * env
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    for i in count:
        bytes.encode_s16(i * 2, int(clampf(mix[i], -1.0, 1.0) * 32000.0))
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = RATE
    w.stereo = false
    w.data = bytes
    return w


func _play(s: AudioStream) -> void:
    if not Store.data.get("sound", true):
        return
    for p in _players:
        if not p.playing:
            p.stream = s
            p.play()
            return
    _players[0].stream = s
    _players[0].play()


# Stops every sound and lets go of it.
func stop_all() -> void:
    for p in _players:
        p.stop()
        p.stream = null


# Quits without a sound still playing. Quitting mid-sound leaves the sound in Godot's audio mixer
# as the engine shuts down, which it reports as leaked objects; a stopped sound needs a moment
# (a few frames aren't always enough) before the mixer lets go of it.
func quit_quietly(code: int = 0) -> void:
    stop_all()
    # wait on the real clock: a game timer can run ahead of it when frames are quick
    var until := Time.get_ticks_msec() + 100
    while Time.get_ticks_msec() < until:
        await get_tree().process_frame
    get_tree().quit(code)


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        quit_quietly()


func tap() -> void:
    _play(_taps[randi() % _taps.size()])


func happy() -> void:
    _play(_happy[mini(_streak, _happy.size() - 1)])
    _streak += 1


func win() -> void:
    _play(_win)


func reset_streak() -> void:
    _streak = 0
