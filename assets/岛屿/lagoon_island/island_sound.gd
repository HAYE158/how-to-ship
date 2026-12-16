extends Node3D
## Short, local Foley sounds. No music bus or shared playback cursor.
const I := preload("res://scripts/prototype/shore_items.gd").Id
const RATE := 22050
# Duration, impact resonance, air/noise, vocal or shell resonance.
const PROFILE := {
	I.RABBIT:[.22,176.,.32,1080.], I.SQUIRREL:[.18,247.,.46,1580.],
	I.FOX_MEAT:[.32,141.,.46,574.], I.BADGER_MEAT:[.34,93.,.47,245.],
	I.RACCOON_MEAT:[.28,165.,.57,662.], I.CRAB:[.15,447.,.64,1810.],
	I.LOBSTER:[.21,303.,.52,1122.], I.JELLYFISH:[.25,161.,.13,472.],
	I.SEA_URCHIN:[.19,356.,.58,968.], I.MOONFIN:[.29,118.,.55,513.],
	"player":[.27,116.,.62,203.], "thump":[.21,86.,.52,0.],
	"badger":[.42,71.,.51,176.], "shell":[.21,380.,.45,1447.],
	"crab":[.34,128.,.47,686.], "shark":[.42,63.,.55,139.],
	"break":[.59,57.,.78,0.], "crack":[.19,245.,.82,980.],
	"pop":[.32,122.,.97,0.], "hook":[.24,309.,.55,1032.], "land":[1.36,49.,.39,0.],
	"rotor":[1.,42.,.63,0.], "falls":[2.,0.,1.,0.]
}
var cache := {}
var counter := {}
var rng := RandomNumberGenerator.new()

func _sample(key, version: int) -> AudioStreamWAV:
	var tag := str(key)+"_"+str(version)
	if cache.has(tag):
		return cache[tag]
	var spec: Array
	if PROFILE.has(key):
		spec = PROFILE[key]
	else:
		spec = [.22,131.+float(int(key)%8)*13.,.67,356.+float(int(key)%9)*64.]
	var snd := AudioStreamWAV.new()
	snd.format = AudioStreamWAV.FORMAT_16_BITS
	snd.mix_rate = RATE
	var n := int(RATE*float(spec[0]))
	var loop: bool = key in ["rotor","falls"] if key is String else false
	var pcm := PackedByteArray()
	pcm.resize(n*2)
	var low := 0.
	var air := 0.
	var phase := 0.
	var throat := 0.
	var base := float(spec[1])*(1.-version*.087)
	var call := float(spec[3])
	var wet: bool = key is int and (key==I.MOONFIN or key>=I.FISH_SILVER and key<=I.FISH_DEEP_GOLD)
	for j in n:
		var t := float(j)/RATE
		var u := float(j)/n
		var white := rng.randf_range(-1.,1.)
		low += (white-low)*.079
		air += (white-air)*.54
		phase += TAU*base*(1.+1.22*exp(-32.*t)-.26*u)/RATE
		throat += TAU*call*(1.1-.4*u+.084*sin(t*81.)+low*.11)/RATE
		var wave := .68*sin(phase)*exp(-10.*u)+float(spec[2])*(air+.87*low)*exp(-4.8*u)
		if call>0.:
			var rasp := .74*sin(throat)+.26*sin(2.08*throat)
			wave += (.13 if wet else .29)*rasp*sin(u*PI)*(.83+.31*sin(t*113.))
		if wet:
			wave += .46*air*maxf(0.,sin(98.*t))*exp(-2.*u)
		if key is String:
			match key:
				"pop":
					wave = (1.5*white+.45*air)*exp(-92.*t)+(.82*sin(phase)+1.6*low)*exp(-18.*t)
				"rotor":
					var beat := pow(.5+.5*cos(t*TAU*17.),4.)
					wave = (.19+.81*beat)*(.56*sin(t*TAU*42.)+1.13*low+.23*air)
				"falls":
					wave = .86*low+.36*air+.08*white
				"land","break":
					var tail := maxf(0.,t-.084)
					wave += (.27*sin(phase*.68)+low*1.2)*exp(-3.5*t)
					wave += (.4*sin(phase*2.65)+white*.23)*exp(-21.*tail)*smoothstep(.06,.085,t)
					wave += air*.4*pow(maxf(0.,sin(t*59.)*cos(23.*t)),2.)*exp(-2.*t)
		wave *= smoothstep(0.,.0015,t)*(1.-smoothstep(.81 if not loop else .997,1.,u))
		pcm.encode_s16(2*j,int(29400.*tanh(wave)))
	snd.data = pcm
	if loop:
		snd.loop_mode = AudioStreamWAV.LOOP_FORWARD
		snd.loop_end = n
	cache[tag] = snd
	return snd

func play_at(key, at: Vector3, db := -4., reach := 5.) -> AudioStreamPlayer3D:
	if DisplayServer.get_name()=="headless":
		return null
	var index := int(counter.get(key,0))
	counter[key] = index+1
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = _sample(key,index%2)
	speaker.position = at
	speaker.unit_size = reach
	speaker.max_distance = reach*8.
	speaker.volume_db = db
	speaker.max_db = minf(db,-2.)
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.play()
	return speaker

func _ready() -> void:
	rng.seed = 397
	if DisplayServer.get_name()!="headless":
		play_at("falls",Vector3(-30.4,.8,3.36),-5.,7.)
		for key in ["land","rotor","hook","break"]:
			_sample(key,0)


func _exit_tree() -> void:
	for source: AudioStreamPlayer3D in get_children():
		source.stop()
		source.stream = null
	cache.clear()
