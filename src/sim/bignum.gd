class_name BigNum
extends RefCounted
## Minimal big number: mantissa + decimal exponent.
## v0 is good up to ~1e300; upgrade path is arbitrary precision
## (see docs/decisions.md #003).

const SUFFIXES := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]

var mantissa := 0.0
var exponent := 0


func _init(v: float = 0.0) -> void:
	_from_double(v)


func _from_double(v: float) -> void:
	if v == 0.0:
		mantissa = 0.0
		exponent = 0
		return
	exponent = int(floor(log(abs(v)) / log(10.0)))
	mantissa = v / pow(10.0, exponent)
	if absf(mantissa) >= 10.0:
		mantissa /= 10.0
		exponent += 1


static func from(v: float) -> BigNum:
	return BigNum.new(v)


func to_float() -> float:
	return mantissa * pow(10.0, exponent)


func add(other: BigNum) -> BigNum:
	var hi := self if exponent >= other.exponent else other
	var lo := other if exponent >= other.exponent else self
	var shift := hi.exponent - lo.exponent
	if shift > 17:
		return hi.duplicate()
	return _make(hi.mantissa + lo.mantissa / pow(10.0, shift), hi.exponent)


func mul(other: BigNum) -> BigNum:
	return _make(mantissa * other.mantissa, exponent + other.exponent)


func duplicate() -> BigNum:
	var b := BigNum.new()
	b.mantissa = mantissa
	b.exponent = exponent
	return b


func to_string_compact() -> String:
	if exponent < 3:
		return "%.2f" % to_float()
	var tier := int(exponent / 3.0)
	if tier >= SUFFIXES.size():
		return "e%d" % exponent
	var m := mantissa * pow(10.0, exponent - tier * 3)
	return "%.2f%s" % [m, SUFFIXES[tier]]


static func _make(m: float, e: int) -> BigNum:
	return BigNum.new(m * pow(10.0, e))
