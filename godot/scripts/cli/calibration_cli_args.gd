class_name CalibrationCliArgs
extends RefCounted

const VALID_FORMATS: Array[String] = ["table", "json", "md"]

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


func to_calibration_request(tuning: SimulationTuningConfig = null) -> CalibrationRunner.CalibrationRequest:
	return CalibrationRunner.CalibrationRequest.make(mode, tuning, seasons, seed_value, matches)


func to_sweep_request() -> CalibrationRunner.SweepRequest:
	var req := CalibrationRunner.SweepRequest.new()
	req.mode = mode
	req.seasons = seasons
	req.matches = matches
	req.seed_value = seed_value
	req.param1 = param1
	req.from1 = from1
	req.to1 = to1
	req.step1 = step1
	req.has_param2 = has_param2
	req.param2 = param2
	req.from2 = from2
	req.to2 = to2
	req.step2 = step2
	return req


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
			var mode_error: String = CalibrationRunner.validate_calibrate_mode(val)
			if not mode_error.is_empty():
				parsed.error = mode_error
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
			var mode_error: String = CalibrationRunner.validate_sweep_mode(val)
			if not mode_error.is_empty():
				parsed.error = mode_error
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

	if not (has_from1 and has_to1 and has_step1):
		parsed.error = "sweep requires --from, --to, and --step"
		return parsed

	var any_p2: bool = has_p2_key or has_from2 or has_to2 or has_step2
	if any_p2:
		if not (has_p2_key and has_from2 and has_to2 and has_step2):
			parsed.error = "2D sweep requires all of --param2, --from2, --to2, and --step2"
			return parsed
		parsed.has_param2 = true

	var validation_error: String = CalibrationRunner.validate_sweep_request(parsed.to_sweep_request(), null)
	if not validation_error.is_empty():
		parsed.error = validation_error
		return parsed

	return parsed


static func _next_value(parsed: CalibrationCliArgs, args: PackedStringArray, idx: int, flag: String) -> String:
	if idx + 1 >= args.size():
		parsed.error = "Missing value for %s" % flag
		return ""
	return args[idx + 1]
