class_name ContentPaths
extends RefCounted
## Whitelist for resource paths received over the network.


const CONTENT_ROOT := "res://content/"


static func is_safe(path: String) -> bool:
	return path.begins_with(CONTENT_ROOT) and path.ends_with(".tres") and not path.contains("..")
