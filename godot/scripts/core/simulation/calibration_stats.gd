class_name CalibrationStats
extends RefCounted


static func mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total: float = 0.0
	for v in values:
		total += v
	return total / float(values.size())


static func variance(values: Array[float], sample: bool = false) -> float:
	var n: int = values.size()
	if n == 0:
		return 0.0
	if sample and n < 2:
		return 0.0
	if not sample and n == 1:
		return 0.0
	var avg: float = mean(values)
	var sum_sq: float = 0.0
	for v in values:
		var diff: float = v - avg
		sum_sq += diff * diff
	var denom: float = float(n - 1) if sample else float(n)
	return sum_sq / denom


static func std_dev(values: Array[float], sample: bool = false) -> float:
	return sqrt(maxf(0.0, variance(values, sample)))


static func morey_pythagorean_expected_wins(
	points_for: float,
	points_against: float,
	matches_played: int,
	exponent: float = 13.91
) -> float:
	if matches_played <= 0:
		return 0.0
	if points_for <= 0.0 and points_against <= 0.0:
		return 0.0
	if points_for <= 0.0:
		return 0.0
	if points_against <= 0.0:
		return float(matches_played)
	var scale: float = maxf(points_for, points_against)
	var pf_pow: float = pow(points_for / scale, exponent)
	var pa_pow: float = pow(points_against / scale, exponent)
	var denom: float = pf_pow + pa_pow
	if denom <= 0.0:
		return 0.0
	return float(matches_played) * (pf_pow / denom)


static func morey_pythagorean_rmsd(
	actual_wins: Array[float],
	points_for: Array[float],
	points_against: Array[float],
	matches_played: int = 82,
	exponent: float = 13.91
) -> float:
	var n: int = mini(actual_wins.size(), mini(points_for.size(), points_against.size()))
	if n <= 0:
		return 0.0
	var sum_sq: float = 0.0
	for i in range(n):
		var expected: float = morey_pythagorean_expected_wins(
			points_for[i],
			points_against[i],
			matches_played,
			exponent
		)
		var diff: float = actual_wins[i] - expected
		sum_sq += diff * diff
	return sqrt(sum_sq / float(n))


static func linear_regression_r_squared(xs: Array[float], ys: Array[float]) -> float:
	var n: int = mini(xs.size(), ys.size())
	if n < 2:
		return 0.0
	var x_sum: float = 0.0
	var y_sum: float = 0.0
	for i in range(n):
		x_sum += xs[i]
		y_sum += ys[i]
	var x_mean: float = x_sum / float(n)
	var y_mean: float = y_sum / float(n)

	var ss_xx: float = 0.0
	var ss_yy: float = 0.0
	var ss_xy: float = 0.0
	for i in range(n):
		var dx: float = xs[i] - x_mean
		var dy: float = ys[i] - y_mean
		ss_xx += dx * dx
		ss_yy += dy * dy
		ss_xy += dx * dy

	if ss_xx <= 1e-12 or ss_yy <= 1e-12:
		return 0.0
	return clampf((ss_xy * ss_xy) / (ss_xx * ss_yy), 0.0, 1.0)


static func compute_margin_variance_r_squared(
	q1_margins: Array[float],
	half_margins: Array[float],
	q3_margins: Array[float],
	q4_2m_margins: Array[float]
) -> Dictionary:
	var var_q1: float = variance(q1_margins, false)
	var var_half: float = variance(half_margins, false)
	var var_q3: float = variance(q3_margins, false)
	var var_q4_2m: float = variance(q4_2m_margins, false)
	var xs: Array[float] = [12.0, 24.0, 36.0, 46.0]
	var ys: Array[float] = [var_q1, var_half, var_q3, var_q4_2m]
	var r_sq: float = linear_regression_r_squared(xs, ys)
	var x_mean: float = mean(xs)
	var y_mean: float = mean(ys)
	var ss_xx: float = 0.0
	var ss_xy: float = 0.0
	for i in range(xs.size()):
		var dx: float = xs[i] - x_mean
		ss_xx += dx * dx
		ss_xy += dx * (ys[i] - y_mean)
	var slope: float = (ss_xy / ss_xx) if ss_xx > 1e-12 else 0.0
	return {
		"var_q1": var_q1,
		"var_half": var_half,
		"var_q3": var_q3,
		"var_q4_2m": var_q4_2m,
		"slope": slope,
		"r_squared": r_sq,
	}
