extends RefCounted
## Small, bounded queue for main-thread environmental work. Each job owns its spatial queue.

const DEFAULT_BUDGET_USEC: int = 2000
const MAX_JOBS: int = 16
const AGING_FRAMES: int = 8

class Job:
	var id: StringName
	var work: Callable
	var priority: int
	var interval: int
	var next_minute: int
	var allowance: int
	var dependencies: Array[StringName]
	var paused: bool
	var waiting: int
	var last_usec: int
	var peak_usec: int
	var runs: int

var budget_usec: int = DEFAULT_BUDGET_USEC
var jobs: Dictionary[StringName, Job] = {}
var last_usec: int
var peak_usec: int
var executed: int
var pending: int
var oldest_minutes: int
var overruns: int


func register(id: StringName, work: Callable, priority: int, interval: int, allowance: int,
		dependencies: Array[StringName] = []) -> bool:
	if jobs.has(id) or jobs.size() >= MAX_JOBS or not work.is_valid():
		return false
	for dependency: StringName in dependencies:
		if not jobs.has(dependency):
			return false
	var job := Job.new()
	job.id = id
	job.work = work
	job.priority = priority
	job.interval = maxi(0, interval)
	job.allowance = allowance
	job.dependencies = dependencies.duplicate()
	jobs[id] = job
	return true


func reset(minute: int) -> void:
	for job: Job in jobs.values():
		job.next_minute = minute
		job.waiting = 0
		job.last_usec = 0
		job.peak_usec = 0
		job.runs = 0
	peak_usec = 0
	overruns = 0


func tick(minute: int, delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	var deadline: int = started + budget_usec
	var due: Array[Job] = []
	for job: Job in jobs.values():
		job.last_usec = 0
		if not job.paused and job.next_minute <= minute:
			due.append(job)
	executed = 0
	while not due.is_empty() and Time.get_ticks_usec() < deadline:
		var best: Job
		var order: int = -2147483648
		for job: Job in due:
			if _blocked(job, due):
				continue
			var score: int = job.priority * AGING_FRAMES + job.waiting
			if score > order:
				best = job
				order = score
		if best == null:
			break
		due.erase(best)
		var begin: int = Time.get_ticks_usec()
		best.work.call(minute, delta, mini(best.allowance, maxi(0, deadline - begin)))
		best.last_usec = Time.get_ticks_usec() - begin
		best.peak_usec = maxi(best.peak_usec, best.last_usec)
		best.runs += 1
		best.waiting = 0
		best.next_minute = minute + best.interval
		executed += 1
	pending = due.size()
	oldest_minutes = 0
	for job: Job in due:
		job.waiting += 1
		oldest_minutes = maxi(oldest_minutes, minute - job.next_minute)
	last_usec = Time.get_ticks_usec() - started
	peak_usec = maxi(peak_usec, last_usec)
	if last_usec > budget_usec:
		overruns += 1


func _blocked(job: Job, due: Array[Job]) -> bool:
	for id: StringName in job.dependencies:
		if jobs[id] in due:
			return true
	return false
