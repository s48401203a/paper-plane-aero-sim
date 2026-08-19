# 纸飞机：气动模拟

Godot 4.7 真尺 6DOF 纸飞机试飞器。浏览器里玩（Vite 预览 Web 导出），也可用桌面端。

**不需要 Three.js。** 场景、折纸机模、镜头、物理都在 Godot 里；Web 导出本身就是 WebGL。再叠 Three.js 会变成两套渲染和两套模型，帮不上气动，也帮不上维护。

仓库：<https://github.com/s48401203a/paper-plane-aero-sim>

---

## 能做什么

- **21 种已知折法**（苏珊 / 宽翼 / 长翼 / 飞镖 / 中村锁等），图鉴可筛选
- **6DOF 气动**：升力、阻力、力矩、软失速、地效、侧滑扶平
- **出手会改航迹**：蓄力、仰角、方位不是同一条固定滑翔
- **天气**：晴朗、轻风、侧风、阵风、降雨、热气流（改风场和纸的质量/阻力）
- **室外夏日试飞场** + **室内 78 m 静风比赛馆**
- **回放**：暂停、逐帧、绕机观察姿态（红=机头，绿=上方，蓝=右翼）

推荐力道（无风积分，约数）：苏珊约 43 m / 11 s，宽翼约 28 m / 9 s，长翼约 51 m / 16 s。69 m 世界纪录是全力甩投，不是手腕轻送。

---

## 环境

| 项 | 版本 / 说明 |
|----|-------------|
| 系统 | macOS Apple Silicon（也可用其它桌面） |
| Godot | **4.7.1.stable**（Homebrew cask 或官网） |
| 导出模板 | 与引擎同版本，Web / gl_compatibility / 单线程 |
| Node | 用于 Vite 预览（`npm install`） |
| 端口 | 默认 **5183**（避开常见 5173 / 5180） |

CLI 常见路径：`/opt/homebrew/bin/godot` 或 `/Applications/Godot.app/Contents/MacOS/Godot`。

---

## 运行

```bash
cd paper-plane-aero-sim
chmod +x start.sh stop.sh
./start.sh --export    # 首次：导出 Web 并启动 Vite
# 已在跑时再改代码：
./start.sh --export    # 只重导出，不新开浏览器标签
```

浏览器打开：<http://127.0.0.1:5183/>

- **不要用 Cmd+Shift+R 硬刷新**（网页不再锁鼠标后一般也不需要）。点顶栏 **「重新载入」**，或点地址栏回车。
- 关闭：`./stop.sh`
- 桌面：`./start.sh --native`
- 编辑器：`./start.sh --editor`（开发时按需，预览请用 Vite）
- 自测：`./start.sh --test`

---

## 操作

| 操作 | 作用 |
|------|------|
| 右键拖动 | 瞄准（方位 / 仰角） |
| 空格 / 左键 | 蓄力投掷（轻点轻滑，满力冲高） |
| Q / E | 微调偏航 |
| P | 回放；回放中再按则重头 |
| 空格（回放） | 暂停 / 继续 |
| ← →（回放） | 逐帧 |
| 鼠标拖（回放） | 绕机看姿态 |
| R | 再投 |
| V | 室外 ↔ 室内馆 |
| F | 切换天气 |
| Tab / 1–9 | 换折法 |
| , / . | 配平 |
| [ ] / - = | 风速 / 风向 |
| 顶栏按钮 | 场地、天气、重新载入 |

---

## 目录

```
data/                 折法与气动系数（planes.json + folds/）
scripts/aero/         气动数学与 6DOF 积分
scripts/plane/        纸飞机节点与折纸网格
scripts/world/        室外场、室内馆、天气
scripts/camera/       瞄准 / 电影跟拍 / 回放绕机
scripts/ui/           HUD、中文字体
scripts/tests/        可失败自测（AeroChecks）
shaders/              纸、草地、馆内地板
fonts/ui_cjk.otf      Noto Sans SC 子集（OFL）
scenes/Main.tscn      入口
start.sh / stop.sh    开发服务
```

气动用真实厘米/克；展示网格大约 60 cm，方便看清折脊，**不参与受力**。

---

## 为什么不用 Three.js

| | Godot | 再加 Three.js |
|--|-------|----------------|
| 3D / WebGL | 已有，Web 导出即浏览器可玩 | 重复一套渲染 |
| 6DOF 物理 | 已在 GDScript | 要对齐两套积分 |
| 折纸外形 | `PaperPlaneMesh` 程序建模 | 还要 glTF 管线 |
| 维护 | 一个工程 | 双引擎同步 |

体素素材可参考 Pirate Nation 官方 CC0 库（可商用、免署名）：  
<https://github.com/proofofplay/piratenation-art/tree/main/Voxel%20Game%20Assets>  
本项目是折纸飞机，该库没有对应机型，所以外形按折法在引擎内生成。

---

## 导出说明

`export/` 不进 Git（体积大，且随引擎版本变）。本地：

```bash
./start.sh --export
```

Web 预设：`gl_compatibility`、单线程（无需 SharedArrayBuffer）。  
`project.godot` 里 Web 渲染器已设为 compatibility。

---

## 许可

- 本仓库代码：**MIT**（见 `LICENSE`）
- `fonts/ui_cjk.otf`：Noto Sans SC 子集，SIL Open Font License 1.1
- Godot 引擎：MIT

---

## 自测

```bash
./start.sh --test
```

依次跑三套检查，应打印 `AeroSelfTest PASS` / `UnitChecks PASS` / `SceneChecks PASS`：

- `scripts/tests/AeroChecks.gd`：整机飞行行为（折法数量、滑翔距离、出手差异、天气、室内静风、回放暂停等）
- `scripts/tests/UnitChecks.gd`：纯函数单元检查（AeroMath / FlightState / FlightIntegrator / WeatherKit / ThrowController / ChaseCamera / FoldLibrary）
- `scripts/tests/SceneChecks.gd`：需要 Autoload 或节点的单元检查（PlaneCatalog / GameState / PaperPlaneMesh / UiFont / 场地边界）
