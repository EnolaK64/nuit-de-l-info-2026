class_name ScannerIntroPopup
extends AcceptDialog


func _ready() -> void:
	call_deferred("open_popup")


func open_popup() -> void:
	popup_centered()
