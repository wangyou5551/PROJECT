# data/m0_config.json — M0 唯一数据表

这个文件是 M0 规则数值、布局、波次、变体的**唯一来源**。`scripts/` 与 `.tscn` 不重复写这些数字。

## 顶层字段

| 字段 | 含义 |
| --- | --- |
| `tick_hz` | 逻辑 tick 频率，基线 60 Hz；所有时长换算为 tick |
| `cells.units_per_cell` | 1 格 = 120 个内部距离单位（整数位移） |
| `cells.front_x / back_x / car_x / spawn_x` | 前排线 0 / 后排 -1 / 车 -2 / 出怪口 4（格） |
| `timing.preview_seconds` | 预告提前量；预告时刻 = 最早接敌时刻 − 这个秒数 |
| `timing.interwave_gap_seconds` | W1 清场到 W2 开始之间的空档（4 秒） |
| `timing.settle_seconds` | 最后一波清场后的停时（1.5 秒） |
| `points.start / max / regen_seconds / move_seconds / move_cost` | 换位点 2→3，15 秒 +1，移动 0.6 秒，每次 1 点 |
| `car.max_hp` | M0 临时车耐久 40 |
| `units.*` | 我方单位：`max_hp/damage/attack_interval_seconds/range_cells` |
| `enemies.*` | 敌人：`max_hp/damage/attack_interval_seconds/speed_cells_per_second/car_damage` |
| `layouts.*` | 3lane / 2lane：车道、行名、初始站位、初始单位位置（同时支持改站位） |
| `run_types.*` | `standard: [W1,W2]`、`preset: [P]` |
| `wave_sets.*` | 各布局的波次脚本：`spawns[{at, lane, enemy, count, start_x}]` |
| `variants.*` | 变体覆盖：`preview_seconds/regen_seconds/layout/wave_set/run_type/start_points`；`desc` 也用于主菜单下拉标签（不在代码里重复写） |
| `tutorial.hints` | 3 条教学文案；`{preview_s}` 会替换为当前预告秒 |

## 时间/距离怎么从表里算出来

- tick = 秒 × `tick_hz`（四舍五入）。例：0.6s → 36 tick；15s → 900 tick。
- `start_x` 是格；`arrival_offset_tick = at_tick + ceil(start_x×120 ÷ 每 tick 位移单位)`。
- 行尸每 tick 1 个内部单位（0.5 格/秒），跑尸每 tick 2 个（1.0 格/秒）。
- 因此基线：W1 t=0 出怪 → t=8 接敌；W2 T 下路行尸出、T+4 上路跑尸出 → T+8 两路同到；P 预置 3 格 / 1.5 格 → t=3 同到。

## 变体（主菜单「测试配置」）

| id | 改变 |
| --- | --- |
| `base` | 3 路 / 预告 3s / 回点 15s / 换位点 2 |
| `2lane` | 布局与波次换成上/下两路（只跑标准局；1 点题固定 3 路） |
| `preview2` / `preview3` | 只改预告秒数（接敌时刻不变） |
| `regen8` / `regen15` | 只改回点秒数 |
| `preset` | 1 点题：`run_type=preset`、`start_points=1`、固定 3 路 / 3 秒 / 15 秒 |

每个标准局变体只改一个变量；要调基线请改 `timing/points/units/enemies/car/layouts` 对应数值。

## 改完怎么验

```text
& $env:GODOT_PATH --headless --path PROJECT --script res://tests/run_tests.gd
```

`tests/test_config.gd` 会校验引用完整性和关键基线；`test_variants.gd` 校验变体只改一个变量。
改数值后如有旧断言失败，请按新表更新对应测试预期（不要反过来改规则迁就测试）。
