class_name CRTOverlay
extends CanvasLayer
## Full-viewport phosphor overlay. Pure view layer: reads the framebuffer,
## never mutates sim state. Toggled with F1 (toggle_crt), default ON.

const SHADER_PATH := "res://src/render/crt.gdshader"

var rect: ColorRect


func _ready() -> void:
	layer = 100
	rect = ColorRect.new()
	rect.name = "PhosphorOverlay"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_PATH)
	rect.material = mat
	add_child(rect)
	# Anchors do not resolve under a CanvasLayer parent; size explicitly.
	_fit()
	get_tree().root.size_changed.connect(_fit)


func _fit() -> void:
	rect.position = Vector2.ZERO
	rect.size = get_viewport().get_visible_rect().size
