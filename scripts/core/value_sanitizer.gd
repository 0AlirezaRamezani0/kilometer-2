class_name ValueSanitizer
extends RefCounted

## Shared boundary validation for persisted settings and LAN customization.
## Invalid types and non-finite numbers fall back per field; valid siblings are
## never discarded. Numeric strings are retained for older settings files.


static func finite_number(value: Variant, fallback: float) -> float:
	var result: float
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			result = float(value)
		TYPE_STRING, TYPE_STRING_NAME:
			var text := str(value).strip_edges()
			if not text.is_valid_float():
				return fallback
			result = text.to_float()
		_:
			return fallback
	return result if is_finite(result) else fallback


static func bounded_number(value: Variant, fallback: float, lower: float, upper: float) -> float:
	return clampf(finite_number(value, fallback), lower, upper)


static func bounded_integer(value: Variant, fallback: int, lower: int, upper: int) -> int:
	# Clamp while still floating-point, before int() could overflow on hostile input.
	return int(bounded_number(value, float(fallback), float(lower), float(upper)))


static func wrapped_index(value: Variant, fallback: int, count: int) -> int:
	if count <= 0:
		return 0
	if typeof(value) == TYPE_INT:
		return posmod(value, count)
	var number := finite_number(value, float(fallback))
	# Old settings can contain numeric strings/floats. Avoid undefined int conversion
	# for huge values; actual catalog indices are tiny.
	if absf(number) > 2147483647.0:
		return posmod(fallback, count)
	return posmod(int(number), count)


static func boolean(value: Variant, fallback: bool) -> bool:
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT, TYPE_FLOAT:
			var n := finite_number(value, -1.0)
			if n == 0.0:
				return false
			if n == 1.0:
				return true
		TYPE_STRING, TYPE_STRING_NAME:
			var text := str(value).strip_edges().to_lower()
			if text == "true" or text == "1":
				return true
			if text == "false" or text == "0":
				return false
	return fallback
