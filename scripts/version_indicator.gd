extends RefCounted
## Compatibility shim for previously shipped HUD scripts (NEXUS used the return value).
## It does not paint or keep a Label, or touch the project name used by existing saves.
static func attach(parent: Node) -> Label:
    var retired := Label.new()
    retired.visible = false
    retired.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(retired)
    retired.queue_free()
    return retired
