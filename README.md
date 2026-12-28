# 净岛 NotchSweep

把 Mac 的刘海变成一块可展开的灵动岛，用来扫描和清理可回收的缓存空间。

鼠标移到刘海上自动展开，移开自动收起。收起时与物理刘海**完全等宽等高**，不占用任何额外像素。

## 特性

- **灵动岛式交互** — 悬停刘海展开，移开收起；点击刘海可展开并钉住
- **Liquid Glass 黑灰毛玻璃** — `NSVisualEffectView` 真实背景模糊，渐变描边与顶部光泽，全部按钮统一玻璃质感
- **果冻按压动效** — 按下先压扁、再反向过冲抖两下回位（squash & stretch 关键帧动画），每个按钮独立触发互不干扰
- **防误触** — 悬停需停留 0.22s 且位移小于 14pt 才展开（快速扫过不触发）；收起后 0.70s 冷却；确认弹窗有 0.60s 武装延迟挡误连点；含高风险项时须**长按 0.9s**确认；按住鼠标期间不自动收起。可在标题栏一键开关，偏好持久化
- **柔和淡入淡出** — 面板与所有弹窗均为「淡入 + 轻微浮现」（缩放 3%、上浮 8pt），非对称时长：出现 0.34s 缓出、消失 0.22s 缓入，收起不拖沓
- **点击水波** — 从按钮扩散的**正弦调制涟漪**，边缘真实起伏而非死板圆圈；振幅随扩散衰减，越远越平。仅 2 层、48 步采样，未点击过的按钮不挂载动画层
- **三档风险分级** — 每一项都标注低 / 中 / 高风险，并给出**具体原因**，不是只贴标签
- **只读扫描** — 扫描阶段不改动任何文件
- **只进废纸篓** — 删除全部走系统废纸篓 API，随时可「放回原处」恢复
- **零依赖构建** — 只需 Command Line Tools，无需完整 Xcode

## 安全设计

这是清理工具，误删的代价很高，所以安全约束写在代码里而不是只写在文档里。

### 硬保护名单

以下路径在代码层面被拒绝，无论风险等级：

```
/  /System  /Library  /Applications  /Users
~  ~/Desktop  ~/Documents  ~/Downloads  ~/Movies  ~/Music  ~/Pictures
~/Library  ~/Library/Application Support  ~/Library/Preferences
~/Library/Keychains  ~/Library/Mail  ~/Library/Messages  ~/Library/Photos
~/Library/Containers  ~/Library/Group Containers  ~/Library/Mobile Documents
~/.ssh  ~/.config  ~/.gnupg  ~/.aws  ~/.kube
```

### 容器与子项区分

`~/Library/Caches` 这类**容器目录本身永不可删**，只能删它的子项。只有 `_cacache`、`pip`、`Homebrew` 这类整体缓存才允许整体删除。

### 删除约束

- 只用 `FileManager.trashItem`，**没有任何 `rm` 或永久删除**
- 每批最多 **10 项**，逐批校验，一旦出错**立即停止**，其余项目不触碰
- 跳过符号链接
- 删除前列出**全部路径**并二次确认；含高风险项时单独红色警示
- **「全选」只勾选低风险与中风险**，高风险必须逐项手动勾选
- 废纸篓只统计占用，**应用不清空废纸篓**

## 风险分级

| 等级 | 含义 | 典型项 |
| --- | --- | --- |
| 低风险 | 删了会自动重建，基本无感 | DerivedData、go-build、崩溃报告、浏览器缓存 |
| 中风险 | 要重新下载或重建，可能等一会儿 | 离线媒体缓存、索引数据库、模拟器缓存 |
| 高风险 | 可能丢真实数据或影响登录，慎删 | 聊天软件缓存、iCloud 目录、账号会话、系统关键服务 |

判定会按实际情况**上调**：

- 应用正在运行 → 至少中风险，提示先退出
- 24 小时内有活动 → 低风险升为中风险
- 1 小时内仍在写入 → 直接判为高风险
- 未能识别用途的缓存 → 保守判为中风险

## 扫描范围

| 类别 | 路径 |
| --- | --- |
| 用户缓存 | `~/Library/Caches` |
| 日志与崩溃报告 | `~/Library/Logs` |
| 开发缓存 | Xcode `DerivedData`、`iOS DeviceSupport`、CoreSimulator 缓存、`~/.npm/_cacache`、`~/.gradle/caches`、`~/.cargo/registry/cache`、pip、Homebrew、SwiftPM |
| 废纸篓 | `~/.Trash`（仅统计） |

## 构建

需要 macOS 14+ 与 Command Line Tools（`xcode-select --install`）。

```bash
git clone <repo>
cd NotchSweep
./build.sh
open build/净岛.app
```

`build.sh` 用 `swiftc` 直接编译并手工组装 `.app` bundle，不需要 Xcode 工程。

### 诊断模式

```bash
# 打印屏幕/刘海几何、窗口层级、贴顶偏差、毛玻璃层配置
build/净岛.app/Contents/MacOS/NotchSweep --diag

# 自动把鼠标移到刘海验证展开，再移开验证收起（结束后还原鼠标位置）
build/净岛.app/Contents/MacOS/NotchSweep --hovertest

# 启动即展开 / 启动即扫描
build/净岛.app/Contents/MacOS/NotchSweep --expand --scan
```

## 测试

```bash
# 安全层：禁删名单、越界拒绝、废纸篓可恢复、批次上限
swiftc -swift-version 5 -o /tmp/t Sources/Model.swift Tests/main.swift && /tmp/t

# 风险引擎：分级判定、动态上调、全选排除高风险、误判回归
# 只读校验：扫描前后文件快照比对
```

| 测试 | 覆盖 |
| --- | --- |
| 安全 | 禁删名单生效、越界删除被拒并立即停止、桌面文件未被移动、废纸篓可恢复、批次上限 |
| 风险 | 三档判定、运行中/近期活动上调、全选排除高风险、QQ音乐/WorkBuddy/Photoshop/Keynote 误判回归 |
| 几何 | 悬停热区覆盖刘海、收起态与刘海等宽等高、展开态贴顶、内容避开刘海遮挡区 |
| 只读 | 扫描前后对全部文件做快照，验证零改动零删除 |
| 果冻动效 | 触发器独立计数、按钮间互不干扰、形变体积近似守恒、四阶段方向正确、总时长合理 |
| 水波 | 半径确有起伏、相位推进改变波形、振幅随扩散衰减、振幅为 0 退化为正圆、层数=2、按需挂载、不拦截点击 |
| 过渡 | 浮现幅度轻微、非对称过渡（插入浮现/移除纯淡出）、六处消失均快于出现、窗口曲线非对称、无残留突兀滑入 |
| 防误触 | 快速扫过不触发、停留达阈值才触发、短掠过不触发、大幅游走重置计时、小幅抖动不打断、离开重置、收起冷却、长按进度与提前松手取消、武装延迟、**未武装时端到端验证删不掉**、高风险要求长按、开关持久化 |

## 防误触参数

| 参数 | 默认值 | 作用 |
| --- | --- | --- |
| `HoverIntent.dwell` | 0.22s | 需在热区连续停留多久才展开 |
| `HoverIntent.stillRadius` | 14pt | 停留期间允许的位移容差，超出则重新计时 |
| `HoverIntent.maxSpeed` | 900pt/s | 超过此速度视为路过，直接重置 |
| `HoverIntent.cooldown` | 0.70s | 收起后的冷却，避免立刻重新展开 |
| 武装延迟 | 0.60s | 确认弹窗弹出后按钮不可用的时间，挡误连点 |
| `HoldGate.required` | 0.90s | 含高风险项时需长按的时长 |

关闭防误触后恢复「扫过即展开、确认无延迟」，适合确定不会误触的场景。

## 已知限制

- **废纸篓统计需要「完全磁盘访问权限」**。未授权时该项显示为受限，其余功能正常。授权入口：系统设置 → 隐私与安全性 → 完全磁盘访问权限。
- 刘海几何依赖 `NSScreen.safeAreaInsets.top` 与 `auxiliaryTopLeftArea`。无刘海机型会退化为居中小面板。
- 内容布局按真实刘海高度动态避让，标题行位于刘海下沿之下。

## 实现要点

几个容易踩的坑，记录在代码注释与此处：

- **窗口层级**：`isFloatingPanel = true` 会把 `level` 重置为 `floating(3)`，低于菜单栏(24)导致面板不可见。必须先设 `isFloatingPanel = false`，再在所有属性配置**之后**设 `level`。
- **贴顶**：override `constrainFrameRect(_:to:)` 返回原 rect，否则 AppKit 会把窗口推离菜单栏区域。
- **毛玻璃对比度**：`NSVisualEffectView` 需强制 `.darkAqua` 外观，否则亮壁纸下白字对比度不足。本项目实测各区域 ≥ 4.8:1。
- **`@State` 宏**：仅有 Command Line Tools 时 SwiftUI 宏插件缺失，改用 `ObservableObject` 管理悬停态与果冻触发计数。
- **果冻动效**：`keyframeAnimator` 的 `trigger` 需要每次点击都变化，用 `AppState.jelly[key]` 计数器驱动；按钮 key 必须唯一，否则多个按钮会一起抖。横向与纵向关键帧反向变化以保持面积近似守恒，才有果冻感而非单纯缩放。
- **防误触与自动化测试**：`--hovertest` 用 `CGWarpMouseCursorPosition` 模拟悬停，但**真人此时移动鼠标会让停留判定失效**——这是功能正确工作，不是 bug。测试已加入干扰识别与重试，检测到外部移动会重新 warp，多次仍被干扰则报 SKIP 而非 FAIL。
- **收起判定**：早期用一次性 `DispatchWorkItem` 延迟收起，存在竞态导致偶发不收起。改为记录「连续离开起始时刻」，满 0.45s 才收起，与悬停判定同一套思路，无竞态且代码更少。
- **水波性能**：`WaveCircle` 用 `animatableData: AnimatablePair<Double, Double>` 同时插值相位与振幅，48 步采样即可平滑。刻意只保留 2 层（柔和水光 + 波动涟漪），并用 `if (state.ripple[key] ?? 0) > 0` 按需挂载——没点过的按钮完全不创建动画层，避免十几个按钮同时挂着动画造成臃肿。水波层 `allowsHitTesting(false)`，不影响点击。

## 免责声明

本项目仅供学习交流。清理操作虽只移入废纸篓，仍请在操作前自行确认并备份重要数据。使用产生的任何后果由使用者自行承担。

## License

MIT
