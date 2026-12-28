import Foundation
import AppKit

var pass = 0, fail = 0
func check(_ c: Bool, _ l: String) {
    if c { pass += 1; print("  PASS  \(l)") } else { fail += 1; print("  FAIL  \(l)") }
}
func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

print("== 快速扫过刘海：不得展开 ==")
do {
    var it = HoverIntent()
    var fired = false
    // 每 0.09s 移动 120pt，速度约 1333pt/s，远超阈值
    for i in 0...12 {
        let t = Double(i) * 0.09
        let inside = i >= 3 && i <= 8
        if it.feed(inside: inside, p: pt(Double(i) * 120, 1000), t: t) { fired = true }
    }
    check(!fired, "横穿热区（1333pt/s）全程未触发")
}

print("\n== 停在刘海上：应当展开 ==")
do {
    var it = HoverIntent()
    var fireAt: Double = -1
    for i in 0...12 {
        let t = Double(i) * 0.05
        if it.feed(inside: true, p: pt(500, 1000), t: t), fireAt < 0 { fireAt = t }
    }
    check(fireAt > 0, "静止停留后触发")
    check(abs(fireAt - 0.22) < 0.06, "触发时刻 \(String(format: "%.2f", fireAt))s ≈ 停留阈值 0.22s")
}

print("\n== 刚到就走的短掠过：不得展开 ==")
do {
    var it = HoverIntent()
    var fired = false
    // 只在热区内停留 0.12s（低于 0.22s 阈值）
    for i in 0...4 {
        let t = Double(i) * 0.04
        let inside = i >= 1 && i <= 3
        if it.feed(inside: inside, p: pt(500, 1000), t: t) { fired = true }
    }
    check(!fired, "停留 0.12s 不足阈值，未触发")
}

print("\n== 热区内大幅游走：停留计时重置 ==")
do {
    var it = HoverIntent()
    var fired = false
    _ = it.feed(inside: true, p: pt(500, 1000), t: 0)
    _ = it.feed(inside: true, p: pt(500, 1000), t: 0.10)
    // 移动 40pt > stillRadius 14
    if it.feed(inside: true, p: pt(540, 1000), t: 0.15) { fired = true }
    check(!fired, "大幅移动后立即重置，未触发")
    // 之后在新位置静止足够久才触发
    var ok = false
    for i in 1...8 {
        let t = 0.15 + Double(i) * 0.05
        if it.feed(inside: true, p: pt(540, 1000), t: t) { ok = true }
    }
    check(ok, "在新位置重新停留足够久后触发")
}

print("\n== 小幅抖动（阈值内）不打断计时 ==")
do {
    var it = HoverIntent()
    var ok = false
    for i in 0...10 {
        let t = Double(i) * 0.04
        let jitter = (i % 2 == 0) ? 0.0 : 6.0
        if it.feed(inside: true, p: pt(500 + jitter, 1000), t: t) { ok = true }
    }
    check(ok, "6pt 抖动在 14pt 容差内，仍能触发")
}

print("\n== 离开热区必须重置 ==")
do {
    var it = HoverIntent()
    _ = it.feed(inside: true, p: pt(500, 1000), t: 0)
    _ = it.feed(inside: true, p: pt(500, 1000), t: 0.15)
    _ = it.feed(inside: false, p: pt(100, 800), t: 0.18)
    let immediate = it.feed(inside: true, p: pt(500, 1000), t: 0.20)
    check(!immediate, "离开再回来，计时从头开始")
}

print("\n== 收起后的冷却期：不得立刻重新展开 ==")
do {
    var it = HoverIntent()
    it.noteCollapsed(at: 10.0)
    var firedDuringCooldown = false
    for i in 0...10 {
        let t = 10.0 + Double(i) * 0.05
        if it.feed(inside: true, p: pt(500, 1000), t: t) { firedDuringCooldown = true }
    }
    check(!firedDuringCooldown, "冷却 0.70s 内持续悬停也不展开")
    var after = false
    for i in 0...12 {
        let t = 10.75 + Double(i) * 0.05
        if it.feed(inside: true, p: pt(500, 1000), t: t) { after = true }
    }
    check(after, "冷却结束后恢复正常触发")
}

print("\n== 长按闸门 ==")
do {
    var g = HoldGate()
    check(g.progress(0) == 0, "未按下进度为 0")
    check(!g.isComplete(0), "未按下不算完成")
    g.begin(100.0)
    check(g.isActive, "按下后进入按住状态")
    check(abs(g.progress(100.45) - 0.5) < 0.02, "按住 0.45s 进度约 50%")
    check(!g.isComplete(100.45), "按住不足 0.90s 未完成")
    check(abs(g.progress(100.90) - 1.0) < 0.001, "按住 0.90s 进度 100%")
    check(g.isComplete(100.90), "达到时长即完成")
    check(g.progress(105.0) == 1.0, "超时后进度封顶不超过 1")
    g.cancel()
    check(!g.isActive && g.progress(101.0) == 0, "提前松手立即归零")
    check(!g.isComplete(101.0), "提前松手不算完成")
}

print("\n== 确认弹窗武装延迟 ==")
let savedGuard = GuardSettings.enabled
let s = AppState()
s.guardEnabled = true
s.openConfirm()
check(s.showConfirm, "弹窗已打开")
check(!s.confirmArmed, "刚弹出时未武装（挡住误连点）")
check(!s.needsHold, "无高风险时不需要长按")

print("\n== 未武装时真的删不掉（端到端）==")
let dir = Safety.home.appendingPathComponent("Library/Caches/NotchSweepGuardTest")
try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
let probe = dir.appendingPathComponent("guard-probe.tmp")
try? "keep me".write(to: probe, atomically: true, encoding: .utf8)
check(FileManager.default.fileExists(atPath: probe.path), "探针文件已创建")

var item = ScanItem(url: probe, name: "guard-probe.tmp", bytes: 7, category: .userCache,
                    modified: Date().addingTimeInterval(-86400 * 5), isSymlink: false)
item.risk = .low; item.riskReason = "测试"
s.items = [item]
s.selected = [probe]
s.performTrash()
check(FileManager.default.fileExists(atPath: probe.path), "未武装 → 文件仍在原处，未被删除")
check(!s.working, "未武装 → 根本没启动删除流程")

print("\n== 武装后可正常删除 ==")
s.confirmArmed = true
s.performTrash()
var gone = false
for _ in 0..<60 {
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    if !FileManager.default.fileExists(atPath: probe.path) { gone = true; break }
}
check(gone, "武装后文件已移入废纸篓")
check(!s.selected.contains(probe), "已删除项从选中集合移除")

print("\n== 高风险触发长按要求 ==")
var hi = ScanItem(url: dir.appendingPathComponent("hi.tmp"), name: "com.tencent.xinWeChat",
                  bytes: 100, category: .userCache, modified: Date().addingTimeInterval(-86400 * 5),
                  isSymlink: false)
hi.risk = .high; hi.riskReason = "聊天缓存"
s.items = [hi]
s.selected = [hi.url]
check(s.needsHold, "选中高风险 → 需要长按确认")
s.guardEnabled = false
check(!s.needsHold, "关闭防误触 → 不再要求长按")
check(s.confirmArmed, "关闭防误触 → 立即武装，无延迟")
s.guardEnabled = true

print("\n== 开关持久化 ==")
s.guardEnabled = false
check(GuardSettings.enabled == false, "关闭状态已写入偏好")
s.guardEnabled = true
check(GuardSettings.enabled == true, "开启状态已写入偏好")
GuardSettings.enabled = savedGuard

try? FileManager.default.removeItem(at: dir)

let src = (try? String(contentsOfFile: "Sources/UI.swift", encoding: .utf8)) ?? ""
let win = (try? String(contentsOfFile: "Sources/NotchWindow.swift", encoding: .utf8)) ?? ""
print("\n== 交互保护与入口 ==")
check(win.contains("NSEvent.pressedMouseButtons != 0"), "按住鼠标时不自动收起")
check(src.contains("key: \"guard\""), "标题栏有防误触开关")
check(src.contains("s.openConfirm()"), "打开确认走武装流程")
check(src.contains("s.closeConfirm()"), "取消会取消武装与长按")
check(src.contains("struct ConfirmActionButton"), "确认按钮为防误触版")
check(src.contains("Long") || src.contains("长按确认移入"), "长按文案存在")

print("\n结果：\(pass) 通过 / \(fail) 失败")
exit(fail == 0 ? 0 : 1)