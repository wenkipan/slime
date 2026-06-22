extends RefCounted

const DEFAULT_PRIORITY := 100

var _listeners := {}
var _next_order := 0


func subscribe(topic: String, owner: Object, method_name: StringName, priority: int = DEFAULT_PRIORITY) -> void:
	if topic == "" or owner == null or method_name == StringName():
		return
	if not _listeners.has(topic):
		_listeners[topic] = []
	for listener in _listeners[topic]:
		if listener.get("owner") == owner and listener.get("method") == method_name:
			return
	_listeners[topic].append({
		"owner": owner,
		"method": method_name,
		"priority": priority,
		"order": _next_order,
	})
	_next_order += 1


func unsubscribe_owner(owner: Object) -> void:
	if owner == null:
		return
	for topic in _listeners.keys():
		var kept: Array = []
		for listener in _listeners[topic]:
			if listener.get("owner") != owner:
				kept.append(listener)
		_listeners[topic] = kept


func publish(topic: String, payload: Dictionary = {}, game = null) -> Dictionary:
	var event := {
		"topic": topic,
		"payload": payload,
		"cancelled": false,
		"results": [],
	}
	var listeners: Array = _listeners.get(topic, []).duplicate()
	listeners.sort_custom(_sort_listeners)
	for listener in listeners:
		var owner: Object = listener.get("owner")
		if owner == null or not is_instance_valid(owner):
			continue
		var method_name: StringName = listener.get("method", StringName())
		if method_name == StringName() or not owner.has_method(method_name):
			continue
		var result = owner.call(method_name, event, game)
		event["results"].append(result)
		if bool(event.get("cancelled", false)):
			break
	return event


func clear() -> void:
	_listeners.clear()
	_next_order = 0


static func _sort_listeners(a: Dictionary, b: Dictionary) -> bool:
	var priority_a := int(a.get("priority", DEFAULT_PRIORITY))
	var priority_b := int(b.get("priority", DEFAULT_PRIORITY))
	if priority_a == priority_b:
		return int(a.get("order", 0)) < int(b.get("order", 0))
	return priority_a < priority_b
