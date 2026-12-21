extends Node

# Short envelopes synthesized once on demand. No audio device or assets needed at boot.
const TONES = {
	"swing":[240,80,0.12], "door":[310,760,0.24], "coin":[940,1350,0.17],
	"cut":[220,48,0.12], "ouch":[136,50,0.19], "trap":[480,75,0.21],
	"splat":[122,32,0.22], "death":[244,72,0.58], "bell":[755,746,1.0],
	"block":[724,290,0.16], "heal":[572,1180,0.39], "deal":[350,790,0.17],
	"upgrade":[589,1178,0.5],
	"alert":[380,880,0.14], "latch":[1110,230,0.08], "tender":[1319,1568,0.13],
	"anvil":[1460,1090,0.22], "sip":[210,510,0.12],
	"ice":[1910,874,0.41], "poison":[258,139,0.49], "push":[159,740,0.20],
	"venom":[402,214,0.13],
	"plate":[560,110,0.10], "bow":[1440,210,0.24], "gate":[164,47,0.39],
}
const RATE = 22050
var enabled := false
var clips := {}

func play(key: String):
	if not enabled or not TONES.has(key):
		return
	if key not in clips:
		clips[key] = _build(key)
	var player := AudioStreamPlayer.new()
	player.stream = clips[key]
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func _build(key: String) -> AudioStreamWAV:
	var a: Array = TONES[key]
	var count := int(RATE * a[2])
	var chord := key in ["bell","deal","coin","heal","upgrade","anvil","ice"]
	var data := PackedByteArray()
	data.resize(2*(count + int(RATE/10.0)))
	var phase := 0.0
	for i in count:
		var u := float(i)/count
		phase += TAU * a[0] * pow(float(a[1])/a[0],u)/RATE
		var level := 4300.0 * minf(i/170.0,1.0) * (1.0-u) * exp(-3.7*u)
		var value := sin(phase)
		if key in ["cut","ouch","splat","gate"]:
			value = fposmod(phase,TAU)/PI - 1
		data.encode_s16(i*2, int(value * level) + data.decode_s16(i*2))
		if chord:
			data.encode_s16((i+int(RATE/10.0))*2, int(sin(phase*1.5) * level * 0.6))
	var sound := AudioStreamWAV.new()
	sound.mix_rate = RATE
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.data = data
	return sound
