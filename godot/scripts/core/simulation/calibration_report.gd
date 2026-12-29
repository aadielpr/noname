class_name CalibrationReport
extends RefCounted


class MetricCheck extends RefCounted:
	var tier: String = ""
	var key: String = ""
	var label: String = ""
	var actual: float = 0.0
	var target: float = 0.0
	var min_bound: float = -INF
	var max_bound: float = INF
	var unit: String = ""
	var passed: bool = false
	var delta: float = 0.0

	static func make_range(
		p_tier: String,
		p_key: String,
		p_label: String,
		p_actual: float,
		p_min: float,
		p_max: float,
		p_target: float = NAN,
		p_unit: String = ""
	) -> MetricCheck:
		var check := MetricCheck.new()
		check.tier = p_tier
		check.key = p_key
		check.label = p_label
		check.actual = p_actual
		check.min_bound = p_min
		check.max_bound = p_max
		check.target = (p_min + p_max) * 0.5 if is_nan(p_target) else p_target
		check.unit = p_unit
		check.passed = not is_nan(p_actual) and p_actual >= p_min and p_actual <= p_max
		check.delta = p_actual - check.target
		return check

	static func make_max(
		p_tier: String,
		p_key: String,
		p_label: String,
		p_actual: float,
		p_max: float,
		p_target: float = NAN,
		p_unit: String = ""
	) -> MetricCheck:
		var check := MetricCheck.new()
		check.tier = p_tier
		check.key = p_key
		check.label = p_label
		check.actual = p_actual
		check.min_bound = -INF
		check.max_bound = p_max
		check.target = p_max if is_nan(p_target) else p_target
		check.unit = p_unit
		check.passed = not is_nan(p_actual) and p_actual <= p_max
		check.delta = p_actual - check.target
		return check

	static func make_min(
		p_tier: String,
		p_key: String,
		p_label: String,
		p_actual: float,
		p_min: float,
		p_target: float = NAN,
		p_unit: String = ""
	) -> MetricCheck:
		var check := MetricCheck.new()
		check.tier = p_tier
		check.key = p_key
		check.label = p_label
		check.actual = p_actual
		check.min_bound = p_min
		check.max_bound = INF
		check.target = p_min if is_nan(p_target) else p_target
		check.unit = p_unit
		check.passed = not is_nan(p_actual) and p_actual >= p_min
		check.delta = p_actual - check.target
		return check

	func format_band() -> String:
		var has_min: bool = not is_inf(min_bound)
		var has_max: bool = not is_inf(max_bound)
		if has_min and has_max:
			return "[%.2f, %.2f]" % [min_bound, max_bound]
		if has_max:
			return "<= %.2f" % max_bound
		if has_min:
			return ">= %.2f" % min_bound
		return "any"

	func format_value(val: float) -> String:
		if unit.is_empty():
			return "%.2f" % val
		return "%.2f %s" % [val, unit]

	func format_delta() -> String:
		var prefix: String = "+" if delta >= 0.0 else ""
		if unit.is_empty():
			return "%s%.2f" % [prefix, delta]
		return "%s%.2f %s" % [prefix, delta, unit]

	func to_dict() -> Dictionary:
		return {
			"tier": tier,
			"key": key,
			"label": label,
			"actual": actual,
			"target": target,
			"min_bound": null if is_inf(min_bound) else min_bound,
			"max_bound": null if is_inf(max_bound) else max_bound,
			"unit": unit,
			"passed": passed,
			"delta": delta,
		}


class SweepPoint extends RefCounted:
	var param1_value: float = 0.0
	var has_param2: bool = false
	var param2_value: float = 0.0
	var passed: bool = false
	var total_checks: int = 0
	var failed_count: int = 0
	var metrics: Dictionary = {}
	var failed_keys: Array[String] = []

	func to_dict() -> Dictionary:
		var d: Dictionary = {
			"param1_value": param1_value,
			"passed": passed,
			"total_checks": total_checks,
			"failed_count": failed_count,
			"metrics": metrics.duplicate(true),
			"failed_keys": failed_keys.duplicate(),
		}
		if has_param2:
			d["param2_value"] = param2_value
		return d


class SweepReport extends RefCounted:
	var mode: String = ""
	var seed_value: int = 0
	var seasons: int = 0
	var param1_key: String = ""
	var param2_key: String = ""
	var elapsed_ms: float = 0.0
	var points: Array[SweepPoint] = []
	var metadata: Dictionary = {}

	func is_2d() -> bool:
		return not param2_key.is_empty()

	func has_passing_point() -> bool:
		for point in points:
			if point.passed:
				return true
		return false

	func passing_points() -> Array[SweepPoint]:
		var result: Array[SweepPoint] = []
		for point in points:
			if point.passed:
				result.append(point)
		return result

	func to_dict() -> Dictionary:
		var serialized_points: Array[Dictionary] = []
		for point in points:
			serialized_points.append(point.to_dict())
		var passing_count: int = passing_points().size()
		return {
			"mode": mode,
			"seed": seed_value,
			"seasons": seasons,
			"param1_key": param1_key,
			"param2_key": param2_key,
			"is_2d": is_2d(),
			"elapsed_ms": elapsed_ms,
			"total_points": points.size(),
			"passing_points": passing_count,
			"has_passing_point": passing_count > 0,
			"points": serialized_points,
			"metadata": metadata.duplicate(true),
		}

	func _collect_metric_keys() -> Array[String]:
		var seen: Dictionary = {}
		var keys: Array[String] = []
		for point in points:
			for k in point.metrics.keys():
				var ks: String = str(k)
				if not seen.has(ks):
					seen[ks] = true
					keys.append(ks)
		keys.sort()
		return keys

	func format_table() -> String:
		var metric_keys: Array[String] = _collect_metric_keys()
		var headers: Array[String] = [param1_key]
		if is_2d():
			headers.append(param2_key)
		headers.append("Status")
		headers.append("Failed")
		for mk in metric_keys:
			headers.append(mk)

		var rows: Array[Array] = []
		for point in points:
			var row: Array[String] = ["%.4f" % point.param1_value]
			if is_2d():
				row.append("%.4f" % point.param2_value)
			row.append("PASS" if point.passed else "FAIL")
			row.append("%d/%d" % [point.failed_count, point.total_checks])
			for mk in metric_keys:
				if point.metrics.has(mk):
					var val: Variant = point.metrics[mk]
					if val is float or val is int:
						row.append("%.2f" % float(val))
					else:
						row.append(str(val))
				else:
					row.append("-")
			rows.append(row)

		var lines: Array[String] = []
		var sweep_desc: String = param1_key if not is_2d() else "%s x %s" % [param1_key, param2_key]
		lines.append("Calibration Sweep | %s | mode=%s seed=%d seasons=%d elapsed=%.1fms" % [
			sweep_desc, mode, seed_value, seasons, elapsed_ms
		])
		lines.append(CalibrationReport._render_ascii_table(headers, rows))
		var passing_count: int = passing_points().size()
		lines.append("Summary: %d/%d sweep points passed (%s)" % [
			passing_count, points.size(), "PASS" if passing_count > 0 else "FAIL"
		])
		return "\n".join(lines)

	func format_json() -> String:
		return JSON.stringify(to_dict(), "\t")

	func format_markdown() -> String:
		var metric_keys: Array[String] = _collect_metric_keys()
		var headers: Array[String] = [param1_key]
		if is_2d():
			headers.append(param2_key)
		headers.append("Status")
		headers.append("Failed")
		for mk in metric_keys:
			headers.append(mk)

		var rows: Array[Array] = []
		for point in points:
			var row: Array[String] = ["%.4f" % point.param1_value]
			if is_2d():
				row.append("%.4f" % point.param2_value)
			row.append("PASS" if point.passed else "FAIL")
			row.append("%d/%d" % [point.failed_count, point.total_checks])
			for mk in metric_keys:
				if point.metrics.has(mk):
					var val: Variant = point.metrics[mk]
					if val is float or val is int:
						row.append("%.2f" % float(val))
					else:
						row.append(str(val))
				else:
					row.append("-")
			rows.append(row)

		var sweep_desc: String = param1_key if not is_2d() else "%s x %s" % [param1_key, param2_key]
		var passing_count: int = passing_points().size()
		var lines: Array[String] = [
			"# Calibration Sweep Report",
			"",
			"- **Parameters:** `%s`" % sweep_desc,
			"- **Mode:** `%s` | **Seed:** `%d` | **Seasons:** `%d` | **Elapsed:** `%.1f ms`" % [
				mode, seed_value, seasons, elapsed_ms
			],
			"- **Result:** **%s** (%d/%d points passed)" % [
				"PASS" if passing_count > 0 else "FAIL", passing_count, points.size()
			],
			"",
			CalibrationReport._render_markdown_table(headers, rows),
		]
		return "\n".join(lines)

	func format(fmt: String) -> String:
		match fmt.to_lower():
			"json":
				return format_json()
			"md", "markdown":
				return format_markdown()
			_:
				return format_table()


var mode: String = ""
var seed_value: int = 0
var seasons: int = 0
var matches_simulated: int = 0
var elapsed_ms: float = 0.0
var checks: Array[MetricCheck] = []
var metadata: Dictionary = {}


func is_all_passed() -> bool:
	for check in checks:
		if not check.passed:
			return false
	return true


func failed_checks() -> Array[MetricCheck]:
	var failed: Array[MetricCheck] = []
	for check in checks:
		if not check.passed:
			failed.append(check)
	return failed


func to_dict() -> Dictionary:
	var serialized_checks: Array[Dictionary] = []
	for check in checks:
		serialized_checks.append(check.to_dict())
	var failed_count: int = failed_checks().size()
	return {
		"mode": mode,
		"seed": seed_value,
		"seasons": seasons,
		"matches_simulated": matches_simulated,
		"elapsed_ms": elapsed_ms,
		"passed": failed_count == 0,
		"total_checks": checks.size(),
		"failed_count": failed_count,
		"checks": serialized_checks,
		"metadata": metadata.duplicate(true),
	}


func format_table() -> String:
	var headers: Array[String] = ["Tier", "Metric", "Actual", "Target", "Band", "Delta", "Status"]
	var rows: Array[Array] = []
	for check in checks:
		rows.append([
			check.tier,
			check.label,
			check.format_value(check.actual),
			check.format_value(check.target),
			check.format_band(),
			check.format_delta(),
			"PASS" if check.passed else "FAIL",
		])
	var passed_count: int = checks.size() - failed_checks().size()
	var lines: Array[String] = [
		"Calibration Report | mode=%s seed=%d seasons=%d matches=%d elapsed=%.1fms" % [
			mode, seed_value, seasons, matches_simulated, elapsed_ms
		],
		_render_ascii_table(headers, rows),
		"Result: %s (%d/%d checks passed)" % [
			"PASS" if is_all_passed() else "FAIL", passed_count, checks.size()
		],
	]
	return "\n".join(lines)


func format_json() -> String:
	return JSON.stringify(to_dict(), "\t")


func format_markdown() -> String:
	var headers: Array[String] = ["Tier", "Metric", "Actual", "Target", "Band", "Delta", "Status"]
	var rows: Array[Array] = []
	for check in checks:
		rows.append([
			check.tier,
			check.label,
			check.format_value(check.actual),
			check.format_value(check.target),
			check.format_band(),
			check.format_delta(),
			"PASS" if check.passed else "FAIL",
		])
	var passed_count: int = checks.size() - failed_checks().size()
	var lines: Array[String] = [
		"# Calibration Report",
		"",
		"- **Mode:** `%s` | **Seed:** `%d` | **Seasons:** `%d` | **Matches:** `%d` | **Elapsed:** `%.1f ms`" % [
			mode, seed_value, seasons, matches_simulated, elapsed_ms
		],
		"- **Result:** **%s** (%d/%d checks passed)" % [
			"PASS" if is_all_passed() else "FAIL", passed_count, checks.size()
		],
		"",
		_render_markdown_table(headers, rows),
	]
	return "\n".join(lines)


func format(fmt: String) -> String:
	match fmt.to_lower():
		"json":
			return format_json()
		"md", "markdown":
			return format_markdown()
		_:
			return format_table()


static func _render_ascii_table(headers: Array[String], rows: Array[Array]) -> String:
	var col_count: int = headers.size()
	var widths: Array[int] = []
	for col in range(col_count):
		widths.append(headers[col].length())
	for row in rows:
		for col in range(mini(col_count, row.size())):
			widths[col] = maxi(widths[col], str(row[col]).length())

	var sep_parts: Array[String] = []
	for w in widths:
		sep_parts.append("-".repeat(w))
	var sep_line: String = "+-" + "-+-".join(sep_parts) + "-+"

	var lines: Array[String] = [sep_line]
	lines.append(_format_ascii_row(headers, widths))
	lines.append(sep_line)
	for row in rows:
		lines.append(_format_ascii_row(row, widths))
	lines.append(sep_line)
	return "\n".join(lines)


static func _format_ascii_row(cells: Array, widths: Array[int]) -> String:
	var padded: Array[String] = []
	for col in range(widths.size()):
		var text: String = str(cells[col]) if col < cells.size() else ""
		padded.append(text.rpad(widths[col], " "))
	return "| " + " | ".join(padded) + " |"


static func _render_markdown_table(headers: Array[String], rows: Array[Array]) -> String:
	var lines: Array[String] = []
	lines.append("| " + " | ".join(headers) + " |")
	var sep: Array[String] = []
	for _h in headers:
		sep.append("---")
	lines.append("| " + " | ".join(sep) + " |")
	for row in rows:
		var cells: Array[String] = []
		for col in range(headers.size()):
			cells.append(str(row[col]) if col < row.size() else "")
		lines.append("| " + " | ".join(cells) + " |")
	return "\n".join(lines)
