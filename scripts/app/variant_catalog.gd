class_name VariantCatalog
extends RefCounted

## 主菜单「测试配置」里的标准局变体：基础 + 可选 A/B + 2 路。1 点题固定基线，不在此列。
## 标签不是写死在代码里：读 data/m0_config.json 的 variants[id].desc（数据表是唯一来源）。

const STANDARD_IDS := ["base", "2lane", "preview2", "preview3", "regen8", "regen15"]


static func label_for(id: String) -> String:
	var cfg := M0Config.load_variant("base")
	if cfg.is_valid():
		var vd: Dictionary = cfg.source_data.get("variants", {})
		var item: Dictionary = vd.get(id, {})
		var desc := str(item.get("desc", ""))
		if desc != "":
			return desc
	return id


static func is_standard_variant(id: String) -> bool:
	return STANDARD_IDS.has(id)
