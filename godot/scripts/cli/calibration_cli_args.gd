class_name CalibrationCliArgs
extends RefCounted

const VALID_CALIBRATE_MODES: Array[String] = ["mirror", "season", "deep", "tactics"]
const VALID_SWEEP_MODES: Array[String] = ["mirror", "season", "tactics"]
const VALID_FORMATS: Array[String] = ["table", "json", "md"]
const MAX_SWEEP_STEPS: int = 100000

var command: String = "smoke"
var mode: String = "mirror"
var seasons: int = 1
var matches: int = 50
var seed_value: int = 1
var config_path: String = ""
var output_format: String = "table"

var param1: String = ""
var from1: float = 0.0
var to1: float = 0.0
var step1: float = 0.0

var has_param2: bool = false
var param2: String = ""
var from2: float = 0.0
var to2: float = 0.0
var step2: float = 0.0

var error: String = ""


func is_valid() -> bool:
	return error.is_empty()


static func parse(args: PackedStringArray) -> CalibrationCliArgs:
	var parsed := CalibrationCliArgs.new()
	if args.is_empty():
		return parsed

	var idx: int = 0
	var first: String = args[0]
	if not first.begins_with("--"):
		if first == "smoke" or first == "calibrate" or first == "sweep":
			parsed.command = first
			idx = 1
		else:
			parsed.error = "Unknown command: '%s' (expected smoke, calibrate, or sweep)" % first
			return parsed
	else:
		parsed.command = "smoke"

	if parsed.command == "smoke":
		parsed.matches = 50
		return _parse_smoke(parsed, args, idx)
	if parsed.command == "calibrate":
		parsed.matches = 0
		return _parse_calibrate(parsed, args, idx)
	parsed.matches = 0
	return _parse_sweep(parsed, args, idx)


static func _parse_smoke(parsed: CalibrationCliArgs, args: PackedStringArray, start_idx: int) -> CalibrationCliArgs:
	var i: int = start_idx
	while i < args.size():
		var flag: String = args[i]
		if flag == "--matches":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_int() or int(val) < 1:
				parsed.error = "--matches must be an integer >= 1 (got '%s')" % val
				return parsed
			parsed.matches = int(val)
			i += 2
		elif flag == "--seed":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_int():
				parsed.error = "--seed must be an integer (got '%s')" % val
				return parsed
			parsed.seed_value = int(val)
			i += 2
		else:
			parsed.error = "Unknown flag for smoke: '%s'" % flag
			return parsed
	return parsed


static func _parse_calibrate(parsed: CalibrationCliArgs, args: PackedStringArray, start_idx: int) -> CalibrationCliArgs:
	var seasons_explicit: bool = false
	var i: int = start_idx
	while i < args.size():
		var flag: String = args[i]
		if flag == "--mode":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not VALID_CALIBRATE_MODES.has(val):
				parsed.error = "Invalid --mode '%s' (expected: %s)" % [val, ", ".join(VALID_CALIBRATE_MODES)]
				return parsed
			parsed.mode = val
			i += 2
		elif flag == "--seasons":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_int() or int(val) < 1:
				parsed.error = "--seasons must be an integer >= 1 (got '%s')" % val
				return parsed
			parsed.seasons = int(val)
			seasons_explicit = true
			i += 2
		elif flag == "--matches":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_int() or int(val) < 1:
				parsed.error = "--matches must be an integer >= 1 (got '%s')" % val
				return parsed
			parsed.matches = int(val)
			i += 2
		elif flag == "--seed":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_int():
				parsed.error = "--seed must be an integer (got '%s')" % val
				return parsed
			parsed.seed_value = int(val)
			i += 2
		elif flag == "--config":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if val.is_empty():
				parsed.error = "--config path cannot be empty"
				return parsed
			parsed.config_path = val
			i += 2
		elif flag == "--format":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not VALID_FORMATS.has(val):
				parsed.error = "Invalid --format '%s' (expected: %s)" % [val, ", ".join(VALID_FORMATS)]
				return parsed
			parsed.output_format = val
			i += 2
		else:
			parsed.error = "Unknown flag for calibrate: '%s'" % flag
			return parsed

	if not seasons_explicit and parsed.mode == "deep":
		parsed.seasons = 3
	return parsed


static func _parse_sweep(parsed: CalibrationCliArgs, args: PackedStringArray, start_idx: int) -> CalibrationCliArgs:
	var has_from1: bool = false
	var has_to1: bool = false
	var has_step1: bool = false
	var has_p2_key: bool = false
	var has_from2: bool = false
	var has_to2: bool = false
	var has_step2: bool = false

	var i: int = start_idx
	while i < args.size():
		var flag: String = args[i]
		if flag == "--param":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			parsed.param1 = val
			i += 2
		elif flag == "--from":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_float():
				parsed.error = "--from must be numeric (got '%s')" % val
				return parsed
			parsed.from1 = float(val)
			has_from1 = true
			i += 2
		elif flag == "--to":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_float():
				parsed.error = "--to must be numeric (got '%s')" % val
				return parsed
			parsed.to1 = float(val)
			has_to1 = true
			i += 2
		elif flag == "--step":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_float():
				parsed.error = "--step must be numeric (got '%s')" % val
				return parsed
			parsed.step1 = float(val)
			has_step1 = true
			i += 2
		elif flag == "--param2":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			parsed.param2 = val
			has_p2_key = true
			i += 2
		elif flag == "--from2":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_float():
				parsed.error = "--from2 must be numeric (got '%s')" % val
				return parsed
			parsed.from2 = float(val)
			has_from2 = true
			i += 2
		elif flag == "--to2":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_float():
				parsed.error = "--to2 must be numeric (got '%s')" % val
				return parsed
			parsed.to2 = float(val)
			has_to2 = true
			i += 2
		elif flag == "--step2":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_float():
				parsed.error = "--step2 must be numeric (got '%s')" % val
				return parsed
			parsed.step2 = float(val)
			has_step2 = true
			i += 2
		elif flag == "--mode":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not VALID_SWEEP_MODES.has(val):
				parsed.error = "Invalid sweep --mode '%s' (expected: %s)" % [val, ", ".join(VALID_SWEEP_MODES)]
				return parsed
			parsed.mode = val
			i += 2
		elif flag == "--seasons":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_int() or int(val) < 1:
				parsed.error = "--seasons must be an integer >= 1 (got '%s')" % val
				return parsed
			parsed.seasons = int(val)
			i += 2
		elif flag == "--matches":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_int() or int(val) < 1:
				parsed.error = "--matches must be an integer >= 1 (got '%s')" % val
				return parsed
			parsed.matches = int(val)
			i += 2
		elif flag == "--seed":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not val.is_valid_int():
				parsed.error = "--seed must be an integer (got '%s')" % val
				return parsed
			parsed.seed_value = int(val)
			i += 2
		elif flag == "--config":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if val.is_empty():
				parsed.error = "--config path cannot be empty"
				return parsed
			parsed.config_path = val
			i += 2
		elif flag == "--format":
			var val: String = _next_value(parsed, args, i, flag)
			if not parsed.is_valid():
				return parsed
			if not VALID_FORMATS.has(val):
				parsed.error = "Invalid --format '%s' (expected: %s)" % [val, ", ".join(VALID_FORMATS)]
				return parsed
			parsed.output_format = val
			i += 2
		else:
			parsed.error = "Unknown flag for sweep: '%s'" % flag
			return parsed

	if parsed.param1.is_empty():
		parsed.error = "sweep requires --param <Key>"
		return parsed
	if not (has_from1 and has_to1 and has_step1):
		parsed.error = "sweep requires --from, --to, and --step"
		return parsed
	if parsed.step1 <= 0.0:
		parsed.error = "--step must be > 0 (got %s)" % str(parsed.step1)
		return parsed
	if parsed.from1 > parsed.to1:
		parsed.error = "--from (%s) cannot be greater than --to (%s)" % [str(parsed.from1), str(parsed.to1)]
		return parsed

	var any_p2: bool = has_p2_key or has_from2 or has_to2 or has_step2
	if any_p2:
		if not (has_p2_key and has_from2 and has_to2 and has_step2) or parsed.param2.is_empty():
			parsed.error = "2D sweep requires all of --param2, --from2, --to2, and --step2"
			return parsed
		if parsed.step2 <= 0.0:
			parsed.error = "--step2 must be > 0 (got %s)" % str(parsed.step2)
			return parsed
		if parsed.from2 > parsed.to2:
			parsed.error = "--from2 (%s) cannot be greater than --to2 (%s)" % [str(parsed.from2), str(parsed.to2)]
			return parsed
		parsed.has_param2 = true

	return parsed


static func _next_value(parsed: CalibrationCliArgs, args: PackedStringArray, idx: int, flag: String) -> String:
	if idx + 1 >= args.size():
		parsed.error = "Missing value for %s" % flag
		return ""
	return args[idx + 1]


static func build_sweep_values(from_val: float, to_val: float, step_val: float) -> Array[float]:
	var values: Array[float] = []
	if step_val <= 0.0 or from_val > to_val:
		return values
	var eps: float = maxf(1e-9, absf(step_val) * 1e-6)
	var idx: int = 0
	while idx < MAX_SWEEP_STEPS:
		var val: float = from_val + float(idx) * step_val
		if val > to_val + eps:
			break
		if val > to_val:
			val = to_val
		values.append(val)
		idx += 1
	return values
