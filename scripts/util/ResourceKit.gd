class_name ResourceKit
extends Object
## 资源加载的统一入口：加载失败会报错，而不是留一个 null 材质让画面变紫。


static func load_shader(path: String) -> Shader:
	if not ResourceLoader.exists(path):
		push_error("着色器不存在: %s" % path)
		return null
	var res := load(path)
	if res is Shader:
		return res
	push_error("着色器类型错误: %s" % path)
	return null
