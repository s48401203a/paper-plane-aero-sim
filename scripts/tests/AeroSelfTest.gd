extends SceneTree
## 无头自测：图鉴导入、气动力、6DOF 积分、折法差异。
## 运行: ./start.sh --test


func _init() -> void:
	quit(AeroChecks.run())
