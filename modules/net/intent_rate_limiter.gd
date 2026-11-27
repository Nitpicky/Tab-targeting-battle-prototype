class_name IntentRateLimiter
extends RefCounted
## Token bucket per peer so a client cannot flood the server with intents.
## (Schema validation itself lives in core Intents.)

const CAPACITY := 20.0
const REFILL_PER_SECOND := 10.0

var _buckets: Dictionary = {}  # peer -> {tokens, t}


func allow(peer_id: int, now: float) -> bool:
	var b: Dictionary = _buckets.get(peer_id, {"tokens": CAPACITY, "t": now})
	b.tokens = minf(CAPACITY, b.tokens + (now - b.t) * REFILL_PER_SECOND)
	b.t = now
	var ok: bool = b.tokens >= 1.0
	if ok:
		b.tokens -= 1.0
	_buckets[peer_id] = b
	return ok


func forget(peer_id: int) -> void:
	_buckets.erase(peer_id)
