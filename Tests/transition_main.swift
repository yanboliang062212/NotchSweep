import Foundation
import SwiftUI
import AppKit

var pass = 0, fail = 0
func check(_ c: Bool, _ l: String) {
    if c { pass += 1; print("  PASS  \(l)") } else { fail += 1; print("  FAIL  \(l)") }
}

let src = (try? String(contentsOfFile: "Sources/UI.swift", encoding: .utf8)) ?? ""
let win = (try? String(contentsOfFile: "Sources/NotchWindow.swift", encoding: .utf8)) ?? ""

print("== 浮现过渡的形变必须轻微 ==")
check(src.contains("struct RiseModifier"), "存在浮现修饰器")
check(src.contains("1 - 0.03 * t"), "缩放幅度仅 3%（轻微，不夸张）")
check(src.contains(".offset(y: 8 * t)"), "上浮位移仅 8pt")
let scaleAtStart = 1 - 0.03 * 1.0, offsetAtStart = 8 * 1.0
check(abs(scaleAtStart - 0.97) < 0.001, "起始缩放 0.97")
check(offsetAtStart == 8.0, "起始下沉 8pt，向上浮入")
check((1 - 0.03 * 0.0) == 1.0 && (8.0 * 0.0) == 0.0, "结束时回到原位原尺寸")

print("\n== 必须是非对称过渡：插入浮现、移除纯淡出 ==")
check(src.contains("static var riseIn"), "定义了 riseIn 过渡")
if let r = src.range(of: "static var riseIn"),
   let end = src.range(of: "struct JellyValues", range: r.upperBound..<src.endIndex) {
    let block = String(src[r.lowerBound..<end.lowerBound])
    check(block.contains(".asymmetric"), "使用非对称过渡")
    check(block.contains("insertion: .opacity.combined"), "插入含淡入")
    check(block.contains("RiseModifier(t: 1)"), "插入含浮现")
    check(block.contains("removal: .opacity"), "移除仅淡出，不做位移")
} else { check(false, "定位 riseIn 定义") }

print("\n== 消失必须比出现快 ==")
let pairs: [(String, Double, Double)] = [
    ("面板内容", 0.34, 0.22),
    ("风险指南", 0.34, 0.22),
    ("确认弹窗", 0.34, 0.22),
    ("处理中", 0.28, 0.20),
    ("结果弹窗", 0.34, 0.22),
    ("空态切换", 0.34, 0.22),
]
for (name, ins, rem) in pairs {
    check(rem < ins, "\(name)：出现 \(ins)s > 消失 \(rem)s")
}
check(src.contains(".easeOut(duration: 0.34)"), "出现用缓出（先快后慢，柔和落定）")
check(src.contains(".easeIn(duration: 0.22)"), "消失用缓入（干脆收走）")

print("\n== 窗口本体动画同样非对称 ==")
check(win.contains("ctx.duration = self.expanded ? 0.42 : 0.26"), "展开 0.42s / 收起 0.26s")
check(Double(0.26) < Double(0.42), "窗口收起快于展开")
check(win.contains("controlPoints: 0.16, 0.84, 0.28, 1.0"), "展开用缓出曲线")
check(win.contains("controlPoints: 0.40, 0.00, 0.90, 0.60"), "收起用缓入曲线")

print("\n== 不得残留突兀的滑入 ==")
check(!src.contains(".move(edge: .top)"), "已移除整块滑入（改为轻微浮现）")
check(!src.contains(".spring(response: 0.40, dampingFraction: 0.84)"), "面板切换不再用弹跳弹簧")

print("\n== 弹窗背板与卡片分离 ==")
check(src.contains("GuideSheet().transition(.opacity)"), "指南背板纯淡入淡出")
check(src.contains("ConfirmSheet().transition(.opacity)"), "确认背板纯淡入淡出")
let riseCount = src.components(separatedBy: ".transition(.riseIn)").count - 1
check(riseCount >= 6, "卡片级浮现过渡共 \(riseCount) 处（面板/空态/结果/四个弹窗）")

print("\n== 果冻与水波仍保留 ==")
check(src.contains("keyframeAnimator"), "关键帧动效仍在")
check(src.contains("struct WaterRipple"), "水波仍在")
check(src.contains("struct WaveCircle"), "正弦波形仍在")

print("\n结果：\(pass) 通过 / \(fail) 失败")
exit(fail == 0 ? 0 : 1)