class_name Errand
extends RefCounted
## Something made off the main thread for somebody who may be gone, or want
## something else, before it is done: a body being sculpted, a man as he is drawn
## from far off.
##
## Whoever sent for it holds on to it, asks now and then whether it is `done`, and
## takes what is in `out`. To give it up he only has to let go of it. Nobody waits:
## the frame used to, and a man killed while his body was being sculpted stood the
## whole game still until the body of a dead man was finished.
##
## What is sent is called with `out`, to put things in, and `off`, to ask between
## one long step and the next whether anybody still wants them (`given_up`), and
## after those with whatever it was bound to.

## What came of it: to be left alone until it is `done`.
var out: Array = []
var _off := Semaphore.new()
var _task := -1

## All there are, wanted or not, until they are finished: by task, [what they are
## given up by, what they are].
static var _under_way := {}
## Those of them that nobody wants any more.
static var _loose: Array[int] = []

static func send(what: Callable, kind: StringName) -> Errand:
	_sweep()
	var e := Errand.new()
	e._task = WorkerThreadPool.add_task(what.bind(e.out, e._off), false, kind)
	_under_way[e._task] = [e._off, kind]
	return e

func done() -> bool:
	if _task >= 0 and (not _under_way.has(_task) or WorkerThreadPool.is_task_completed(_task)):
		_finish(_task)
		_task = -1
	return _task < 0

## Whether nobody wants it any more, asked by what is making it.
static func given_up(off: Semaphore) -> bool:
	return off.try_wait()

## How many of this kind are being made. One given up counts until it has stopped:
## it has a thread as much as any other.
static func under_way(kind: StringName) -> int:
	_sweep()
	var n := 0
	for e: Array in _under_way.values():
		if e[1] == kind:
			n += 1
	return n

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0 and _under_way.has(_task):
		_off.post()
		_loose.append(_task)

static func _finish(task: int) -> void:
	if _under_way.erase(task):
		WorkerThreadPool.wait_for_task_completion(task)

static func _sweep() -> void:
	if _loose.is_empty():
		return
	for t: int in _loose.duplicate():
		if WorkerThreadPool.is_task_completed(t):
			_finish(t)
			_loose.erase(t)

## The game is closing. These are waited for: they have hold of meshes, and there
## would be nothing left to free them on.
static func finish() -> void:
	for e: Array in _under_way.values():
		(e[0] as Semaphore).post()
	for t: int in _under_way.keys():
		_finish(t)
	_loose.clear()
