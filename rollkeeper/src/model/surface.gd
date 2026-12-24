class_name Surface
extends RefCounted
## Table surfaces. "auto" follows the colour scheme: felt in dark mode, linen in light mode.

const IDS: Array[String] = ["auto", "felt", "linen", "walnut", "slate"]
## Opened for 24 hours by watching an ad. The tables that "auto" uses stay free.
const PREMIUM: Array[String] = ["walnut", "slate"]
const BASE: Dictionary[String, Color] = {
	"felt": Color("1e3b33"), "walnut": Color("4a3022"), "slate": Color("23262c"), "linen": Color("e9e3d6"),
}


static func resolve(id: String, dark: bool) -> String:
	if BASE.has(id):
		return id
	return "felt" if dark else "linen"


static func name_key(id: String) -> String:
	return "SURFACE_" + id.to_upper()


static func texture(id: String) -> Texture2D:
	return load("res://assets/textures/%s.png" % id)


static func roughness(id: String) -> float:
	return {"walnut": 0.5, "slate": 0.7}.get(id, 0.95)
