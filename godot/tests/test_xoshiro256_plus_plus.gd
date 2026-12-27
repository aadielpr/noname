extends GutTest


func test_same_seed_produces_identical_sequences() -> void:
	var rng_a := Xoshiro256PlusPlus.new(123456789)
	var rng_b := Xoshiro256PlusPlus.new(123456789)

	for _i in range(64):
		assert_eq(rng_a.next_u64(), rng_b.next_u64())
		assert_eq(rng_a.next_double(), rng_b.next_double())
		assert_eq(rng_a.next_int(10, 50), rng_b.next_int(10, 50))

	assert_true(rng_a.capture_state().equals(rng_b.capture_state()))


func test_different_seeds_produce_different_sequences() -> void:
	var rng_a := Xoshiro256PlusPlus.new(1)
	var rng_b := Xoshiro256PlusPlus.new(2)
	var any_diff: bool = false
	for _i in range(16):
		if rng_a.next_u64() != rng_b.next_u64():
			any_diff = true
			break
	assert_true(any_diff)


func test_capture_and_restore_state_replays_exact_subsequent_stream() -> void:
	var original := Xoshiro256PlusPlus.new(42)
	for _i in range(25):
		original.next_u64()

	var saved_state: Xoshiro256PlusPlusState = original.capture_state()
	var parsed_state: Xoshiro256PlusPlusState = Xoshiro256PlusPlusState.parse(saved_state.to_hex_string())
	assert_not_null(parsed_state)
	assert_true(saved_state.equals(parsed_state))

	var restored: Xoshiro256PlusPlus = Xoshiro256PlusPlus.from_state(parsed_state)
	assert_not_null(restored)

	for _i in range(100):
		assert_eq(original.next_u64(), restored.next_u64())
	assert_true(original.capture_state().equals(restored.capture_state()))


func test_from_state_rejects_all_zero_state() -> void:
	var zero := Xoshiro256PlusPlusState.new(0, 0, 0, 0)
	assert_null(Xoshiro256PlusPlus.from_state(zero))
	assert_push_error("all zeroes")


func test_format_u64_hex_handles_high_bit_values() -> void:
	var high_val: int = (0xFEDCBA98 << 32) | 0x76543210
	var hex: String = Xoshiro256PlusPlusState.format_u64_hex(high_val)
	assert_eq(hex, "FEDCBA9876543210")
	var parsed: Dictionary = Xoshiro256PlusPlusState.parse_u64_hex(hex)
	assert_true(parsed["ok"])
	assert_eq(parsed["value"], high_val)


func test_next_double_and_next_int_stay_within_bounds() -> void:
	var rng := Xoshiro256PlusPlus.new(9999)
	for _i in range(1000):
		var d: float = rng.next_double()
		assert_gte(d, 0.0)
		assert_lt(d, 1.0)
		var n: int = rng.next_int(-5, 7)
		assert_between(n, -5, 6)
		var m: int = rng.next_int_max(10)
		assert_between(m, 0, 9)
