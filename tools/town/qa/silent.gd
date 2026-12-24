extends RefCounted
## The end of a test that has run the whole game: the sounds that were playing go only when
## the audio thread has had its turn. That is a matter of real time, and without a picture
## the frames run ahead of it. Whoever quits before that leaves them behind, and the engine
## reports it as an error. Waits until nothing has gone for half a second.
static func wait(tree: SceneTree) -> void:
	var last := -1.
	var since := Time.get_ticks_msec()
	while Time.get_ticks_msec()-since<500:
		OS.delay_msec(10)
		await tree.process_frame
		var count := Performance.get_monitor(Performance.OBJECT_COUNT)
		if count!=last: since = Time.get_ticks_msec()
		last = count
