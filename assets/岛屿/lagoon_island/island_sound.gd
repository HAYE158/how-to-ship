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
	"pop":[.36,136.,.98,0.], "pop_tide":[.44,158.,.96,620.],
	"crit":[.16,1420.,.22,2140.], "reload_out":[.14,420.,.38,1680.],
	"reload_in":[.19,560.,.42,2260.], "splash_small":[.22,210.,.88,0.],
	"hook":[.24,309.,.55,1032.], "land":[1.36,49.,.39,0.],
	"hut_land":[1.65,42.,.42,0.], "bite":[.16,210.,.72,0.],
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
	var sub_low := 0.
	var air := 0.
	var phase := 0.
	var throat := 0.
	var base := float(spec[1])*(1.-version*.087)
	var call := float(spec[3])
	var wet: bool = key is int and (key==I.MOONFIN or key>=I.FISH_SILVER and key<=I.FISH_DEEP_GOLD)
	var raw := PackedFloat32Array()
	if key is String and key == "hut_land":
		raw.resize(n)
	for j in n:
		var t := float(j)/RATE
		var u := float(j)/n
		var white := rng.randf_range(-1.,1.)
		low += (white-low)*.079
		sub_low += (low-sub_low)*.045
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
				"bite":
					var crunch_1 := (1.15 * white + 0.85 * air) * exp(-62. * t)
					var crunch_2 := (0.90 * white + 0.75 * air) * exp(-68. * maxf(0., t - .058)) * smoothstep(.050, .062, t)
					var thud := 0.62 * sin(t * TAU * lerpf(210., 125., u)) * exp(-28. * t)
					wave = crunch_1 * 0.52 + crunch_2 * 0.48 + thud * 0.45
				"hut_land":
					# Deep heavy downward bass thud ("咚"): 46 -> 32 Hz sine + double low-passed rumble, zero crisp high crack.
					var sweep_freq := lerpf(46.0, 32.0, smoothstep(0.0, 0.52, t))
					var sub_body := sin(t * TAU * sweep_freq) * exp(-2.85 * t)
					var sub_weight := sin(t * TAU * 38.0) * exp(-4.1 * t)
					var rumble := sub_low * 3.4 * exp(-2.4 * t) + low * 0.38 * exp(-5.8 * t)
					var env := smoothstep(0.0, 0.008, t) * (1.0 - smoothstep(0.76, 1.0, u))
					raw[j] = (1.15 * sub_body + 0.55 * sub_weight + rumble) * env
					continue
				"pop":
					var crack := (1.85 * white + 0.65 * air) * exp(-135. * t)
					var body_thump := (1.15 * sin(phase * 1.05) + 1.55 * low) * exp(-22. * t)
					var slide_t := maxf(0., t - .028)
					var slide_click := 0.34 * sin(t * TAU * (2150. + float(version) * 90.)) * exp(-110. * slide_t) * smoothstep(.024, .031, t)
					var sea_tail := (0.28 * air + 0.22 * low) * exp(-7.5 * t) * smoothstep(.02, .055, t)
					wave = crack + body_thump + slide_click + sea_tail
				"pop_tide":
					var p_crack := (1.95 * white + 0.72 * air) * exp(-118. * t)
					var p_thump := (1.25 * sin(phase * 0.92) + 1.65 * low) * exp(-17. * t)
					var tide_ring := (0.62 * sin(t * TAU * lerpf(740., 330., smoothstep(0., .28, t))) + 0.32 * sin(t * TAU * 1120.)) * exp(-9.5 * t)
					wave = p_crack + p_thump + tide_ring + 0.25 * air * exp(-6.5 * t)
				"crit":
					wave = (0.78 * sin(t * TAU * 1440.) + 0.52 * sin(t * TAU * 2160.) + 0.16 * air) * exp(-21. * t)
				"reload_out":
					var step_t := maxf(0., t - .045)
					wave = (0.55 * sin(t * TAU * 480.) + 0.4 * air) * exp(-55. * t) + 0.45 * sin(t * TAU * 1650.) * exp(-85. * step_t) * smoothstep(.04, .052, t)
				"reload_in":
					var rack_t := maxf(0., t - .065)
					wave = (0.62 * sin(t * TAU * 620.) + 0.36 * air) * exp(-48. * t) + (0.68 * sin(t * TAU * 2240.) + 0.35 * white) * exp(-62. * rack_t) * smoothstep(.058, .072, t)
				"splash_small":
					var plop := 0.72 * sin(t * TAU * lerpf(190., 460., smoothstep(0., .08, t))) * exp(-24. * t)
					wave = plop + (0.78 * air + 0.45 * low) * exp(-12. * t)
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
	if not raw.is_empty():
		var sq_sum := 0.0
		for v in raw:
			sq_sum += v * v
		var rms := sqrt(sq_sum / maxf(1.0, float(n)))
		var gain := clampf(0.28 / maxf(rms, 0.001), 0.4, 2.2)
		for j in n:
			pcm.encode_s16(2 * j, int(29400.0 * tanh(raw[j] * gain)))
	snd.data = pcm
	if loop:
		snd.loop_mode = AudioStreamWAV.LOOP_FORWARD
		snd.loop_end = n
	cache[tag] = snd
	return snd

func play_at(key, at: Vector3, db := -4., reach := 5., repeatable := false) -> AudioStreamPlayer3D:
	if DisplayServer.get_name()=="headless":
		return null
	var index := 0
	if not repeatable:
		index = int(counter.get(key,0))
		counter[key] = index+1
	var speaker := AudioStreamPlayer3D.new()
	var variants := 4 if (key is String and key in ["pop", "pop_tide"]) else 2
	speaker.stream = _sample(key,index%variants)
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
		for key in ["land","hut_land","bite","rotor","hook","break","pop","pop_tide","crit","reload_out","reload_in","splash_small"]:
			_sample(key,0)


func _exit_tree() -> void:
	for source: AudioStreamPlayer3D in get_children():
		source.stop()
		source.stream = null
	cache.clear()
