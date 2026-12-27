import Foundation
import SwiftUI
import AppKit

var pass = 0, fail = 0
func check(_ c: Bool, _ l: String) {
    if c { pass += 1; print("  PASS  \(l)") } else { fail += 1; print("  FAIL  \(l)") }
}

let rect = CGRect(x: 0, y: 0, width: 100, height: 100)
func radii(_ phase: Double, _ am: Double) -> [Double] {
    let shape = WaveCircle(phase: phase, amplitude: am)
    let p = shape.path(in: rect)
    var out: [Double] = []
    let c = CGPoint(x: 50, y: 50)
    p.forEach { el in
        switch el {
        case .move(let pt), .line(let pt):
            out.append(hypot(pt.x - c.x, pt.y - c.y))
        default: break
        }
    }
    return out
}

print("== 波形必须真的起伏（不是正圆）==")
let r0 = radii(0, 0.055)
check(r0.count >= 48, "路径采样点 \(r0.count) 个（48 步，足够平滑又不臃肿）")
let mn = r0.min()!, mx = r0.max()!
check(mx - mn > 1.0, "半径存在起伏：最小 \(String(format: "%.2f", mn)) 最大 \(String(format: "%.2f", mx))")
check(abs(mx - 50 * 1.055) < 1.5, "波峰达到基准半径 +5.5%")
check(abs(mn - 50 * 0.945) < 1.5, "波谷落到基准半径 -5.5%")

print("\n== 相位推进必须改变波形（这才是波动）==")
let r1 = radii(2.2, 0.055)
var diff = 0.0
for i in 0..<min(r0.count, r1.count) { diff += abs(r0[i] - r1[i]) }
check(diff > 20, "相位 0 → 2.2 波形显著变化（累计差异 \(String(format: "%.1f", diff))）")
let r2 = radii(4.4, 0.055)
var diff2 = 0.0
for i in 0..<min(r1.count, r2.count) { diff2 += abs(r1[i] - r2[i]) }
check(diff2 > 20, "相位 2.2 → 4.4 继续波动（累计差异 \(String(format: "%.1f", diff2))）")

print("\n== 振幅必须随扩散衰减（水波越远越平）==")
let aStart = radii(0, 0.075), aMid = radii(0, 0.040), aEnd = radii(0, 0.012)
func spread(_ r: [Double]) -> Double { r.max()! - r.min()! }
check(spread(aStart) > spread(aMid), "起始振幅 > 中段（\(String(format: "%.2f", spread(aStart))) > \(String(format: "%.2f", spread(aMid)))）")
check(spread(aMid) > spread(aEnd), "中段振幅 > 末段（\(String(format: "%.2f", spread(aMid))) > \(String(format: "%.2f", spread(aEnd)))）")
check(spread(aEnd) < 1.5, "末段几乎归于平静")

print("\n== 振幅为 0 时退化为正圆 ==")
let flat = radii(0, 0)
check(spread(flat) < 0.01, "无振幅时是标准圆")

print("\n== 精简：只保留 2 层 ==")
let src = (try? String(contentsOfFile: "Sources/UI.swift", encoding: .utf8)) ?? ""
check(!src.contains("RippleRing"), "旧的多层 RippleRing 已移除")
if let start = src.range(of: "struct WaterRipple: View"),
   let end = src.range(of: ".allowsHitTesting(false)", range: start.upperBound..<src.endIndex) {
    let body = String(src[start.lowerBound..<end.upperBound])
    let layers = body.components(separatedBy: "keyframeAnimator").count - 1
    check(layers == 2, "水波层数 = \(layers)（1 层柔和水光 + 1 层波动涟漪）")
} else { check(false, "定位 WaterRipple 源码") }
check(src.contains("if (state.ripple[key] ?? 0) > 0"), "未点击过的按钮不挂载动画层")
check(src.contains(".allowsHitTesting(false)"), "水波不拦截点击")

print("\n== 触发独立性 ==")
let s = AppState()
s.poke("scan")
check(s.ripple["scan"] == 1 && s.jelly["scan"] == 1, "果冻与水波同步触发")
s.poke("pin")
check(s.ripple["scan"] == 1 && s.ripple["pin"] == 1, "按钮之间水波互不干扰")
check(s.ripple["quit"] == nil, "未点击的按钮无水波记录（也就不挂载）")

print("\n结果：\(pass) 通过 / \(fail) 失败")
exit(fail == 0 ? 0 : 1)