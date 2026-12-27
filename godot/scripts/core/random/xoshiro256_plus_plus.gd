class_name Xoshiro256PlusPlus
extends RefCounted

const DOUBLE_SCALE: float = 1.0 / 9007199254740992.0 # 1.0 / (1 << 53)
const MAX_INT63: int = 0x7FFFFFFFFFFFFFFF

# SplitMix64 constants built from 32-bit halves so no literal exceeds signed int64 max.
const SM_GAMMA: int = (0x9E3779B9 << 32) | 0x7F4A7C15
const SM_MUL1: int = (0xBF58476D << 32) | 0x1CE4E5B9
const SM_MUL2: int = (0x94D049BB << 32) | 0x133111EB

var _s0: int
var _s1: int
var _s2: int
var _s3: int


func _init(seed_value: int = 0, use_raw_state: bool = false, state: Xoshiro256PlusPlusState = null) -> void:
	if use_raw_state and state != null:
		_s0 = state.s0
		_s1 = state.s1
		_s2 = state.s2
		_s3 = state.s3
		return
	var sm_state: Array[int] = [seed_value]
	_s0 = next_splitmix64(sm_state)
	_s1 = next_splitmix64(sm_state)
	_s2 = next_splitmix64(sm_state)
	_s3 = next_splitmix64(sm_state)


static func from_state(state: Xoshiro256PlusPlusState) -> Xoshiro256PlusPlus:
	if state == null or state.is_zero():
		push_error("xoshiro256++ state cannot be null or all zeroes.")
		return null
	return Xoshiro256PlusPlus.new(0, true, state)


func capture_state() -> Xoshiro256PlusPlusState:
	return Xoshiro256PlusPlusState.new(_s0, _s1, _s2, _s3)


func next_u64() -> int:
	var result: int = rotl64(_s0 + _s3, 23) + _s0
	var t: int = _s1 << 17

	_s2 ^= _s0
	_s3 ^= _s1
	_s1 ^= _s2
	_s0 ^= _s3

	_s2 ^= t
	_s3 = rotl64(_s3, 45)

	return result


func next_double() -> float:
	return float(ushr64(next_u64(), 11)) * DOUBLE_SCALE


func next_int_max(max_exclusive: int) -> int:
	if max_exclusive <= 0:
		push_error("max_exclusive must be positive.")
		return 0
	return next_int(0, max_exclusive)


func next_int(min_inclusive: int, max_exclusive: int) -> int:
	if min_inclusive >= max_exclusive:
		push_error("max_exclusive must be greater than min_inclusive.")
		return min_inclusive
	var span: int = max_exclusive - min_inclusive
	# Use 63-bit non-negative samples to avoid signed int64 modulo pitfalls.
	var threshold: int = ((MAX_INT63 % span) + 1) % span
	while true:
		var r: int = ushr64(next_u64(), 1)
		if r >= threshold:
			return min_inclusive + (r % span)
	return min_inclusive


func chance(probability: float) -> bool:
	if probability <= 0.0:
		return false
	if probability >= 1.0:
		return true
	return next_double() < probability


static func ushr64(x: int, k: int) -> int:
	if k <= 0:
		return x
	if k >= 64:
		return 0
	return ((x >> 1) & MAX_INT63) >> (k - 1)


static func rotl64(x: int, k: int) -> int:
	var shift: int = k & 63
	if shift == 0:
		return x
	return (x << shift) | ushr64(x, 64 - shift)


# Wrapping unsigned 64-bit multiplication via 4x16-bit limbs to avoid signed int64 UB/overflow.
static func mul64(a: int, b: int) -> int:
	var a0: int = a & 0xFFFF
	var a1: int = ushr64(a, 16) & 0xFFFF
	var a2: int = ushr64(a, 32) & 0xFFFF
	var a3: int = ushr64(a, 48) & 0xFFFF

	var b0: int = b & 0xFFFF
	var b1: int = ushr64(b, 16) & 0xFFFF
	var b2: int = ushr64(b, 32) & 0xFFFF
	var b3: int = ushr64(b, 48) & 0xFFFF

	var c0: int = a0 * b0
	var c1: int = ushr64(c0, 16) + a0 * b1 + a1 * b0
	var c2: int = ushr64(c1, 16) + a0 * b2 + a1 * b1 + a2 * b0
	var c3: int = ushr64(c2, 16) + a0 * b3 + a1 * b2 + a2 * b1 + a3 * b0

	return (c0 & 0xFFFF) | ((c1 & 0xFFFF) << 16) | ((c2 & 0xFFFF) << 32) | ((c3 & 0xFFFF) << 48)


static func next_splitmix64(state_ref: Array[int]) -> int:
	var z: int = state_ref[0] + SM_GAMMA
	state_ref[0] = z
	z = mul64(z ^ ushr64(z, 30), SM_MUL1)
	z = mul64(z ^ ushr64(z, 27), SM_MUL2)
	return z ^ ushr64(z, 31)
