class_name Num
extends RefCounted
## Number formatting shared by every screen. Incremental games live or die by
## legible numbers, so this is deliberately its own tiny module.

const SUFFIXES: Array[String] = [
	"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No",
	"Dc", "UDc", "DDc", "TDc", "QaDc", "QiDc", "SxDc", "SpDc", "OcDc", "NoDc", "Vg"
]
const INFINITY_STR := "∞"


static func fmt(value: float, notation: String = "named") -> String:
	if is_nan(value):
		return "—"
	if is_inf(value):
		return INFINITY_STR if value > 0.0 else "-" + INFINITY_STR
	var neg: bool = value < 0.0
	var v: float = absf(value)
	if v < 0.0001 and v > 0.0:
		return (("-" if neg else "") + "<0.0001")
	if v < 1000.0:
		return ("-" if neg else "") + _small(v)
	if notation == "scientific":
		return ("-" if neg else "") + _scientific(v)
	var tier: int = int(floor(log(v) / log(1000.0)))
	if tier < SUFFIXES.size():
		var scaled: float = v / pow(1000.0, float(tier))
		var txt := ""
		if scaled < 10.0:
			txt = "%.2f" % scaled
		elif scaled < 100.0:
			txt = "%.1f" % scaled
		else:
			txt = "%.0f" % scaled
		return ("-" if neg else "") + txt + " " + SUFFIXES[tier]
	return ("-" if neg else "") + _scientific(v)


static func _small(v: float) -> String:
	if v >= 100.0:
		return "%.0f" % v
	if v >= 10.0:
		return "%.1f" % v
	# Show up to two meaningful decimals without trailing noise.
	var s := "%.2f" % v
	if s.ends_with("0"):
		s = s.substr(0, s.length() - 1)
	if s.ends_with("0") and s.ends_with(".0"):
		s = s.substr(0, s.length() - 2)
	if s.ends_with("."):
		s = s.substr(0, s.length() - 1)
	return s


static func _scientific(v: float) -> String:
	var e: int = int(floor(log(v) / log(10.0)))
	var m: float = v / pow(10.0, float(e))
	if m >= 9.995:
		m /= 10.0
		e += 1
	return "%.2fe%d" % [m, e]


static func whole(value: float, notation: String = "named") -> String:
	# Whole-number formatter for costs, counts and levels.
	if is_inf(value):
		return INFINITY_STR
	if value < 0.0:
		return "-" + whole(-value, notation)
	if value < 1000.0:
		return "%d" % int(round(value))
	if value < 1000000.0 and notation == "named":
		# Thousands separators are easier to parse for mid-sized counts.
		var s := "%d" % int(round(value))
		var out := ""
		var c := 0
		for i in range(s.length() - 1, -1, -1):
			out = s[i] + out
			c += 1
			if c % 3 == 0 and i > 0:
				out = "," + out
		return out
	return fmt(value, notation)


static func pct(fraction: float, decimals: int = 0) -> String:
	var v := fraction * 100.0
	if decimals <= 0:
		return "%d%%" % int(round(v))
	return ("%." + str(decimals) + "f%%") % v


static func mult(value: float) -> String:
	if value >= 1000.0:
		return "×" + fmt(value)
	if value >= 100.0:
		return "×%.0f" % value
	if value >= 10.0:
		return "×%.1f" % value
	return "×%.2f" % value


static func signed_pct(fraction: float) -> String:
	return ("+" if fraction >= 0.0 else "") + pct(fraction, 1).replace(".0%", "%")


static func time(seconds: float) -> String:
	if seconds <= 0.0:
		return "0s"
	if seconds < 60.0:
		return "%ds" % int(floor(seconds))
	if seconds < 3600.0:
		return "%dm %02ds" % [int(seconds) / 60, int(seconds) % 60]
	if seconds < 86400.0:
		return "%dh %02dm" % [int(seconds) / 3600, (int(seconds) % 3600) / 60]
	return "%dd %02dh" % [int(seconds) / 86400, (int(seconds) % 86400) / 3600]


static func time_clock(seconds: float) -> String:
	var s: int = int(max(0.0, floor(seconds)))
	return "%d:%02d" % [s / 60, s % 60]


static func safe_add(a: float, b: float) -> float:
	# Keep arithmetic inside IEEE-754 range; far beyond any UI-relevant value.
	return clampf(a + b, -1.0e300, 1.0e300)


static func safe_mul(a: float, b: float) -> float:
	return clampf(a * b, -1.0e300, 1.0e300)
