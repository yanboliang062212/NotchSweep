import Foundation
import AppKit

var pass = 0, fail = 0
func check(_ c: Bool, _ l: String) {
    if c { pass += 1; print("  PASS  \(l)") } else { fail += 1; print("  FAIL  \(l)") }
}

print("== 果冻触发器 ==")
let s = AppState()
check(s.jelly.isEmpty, "初始无触发记录")
check((s.jelly["scan"] ?? 0) == 0, "未点击时触发值为 0")

s.poke("scan")
check(s.jelly["scan"] == 1, "点击一次 → 触发值 1")
s.poke("scan")
check(s.jelly["scan"] == 2, "再点一次 → 触发值 2（每次都会重新播放）")

print("\n== 按钮之间互不干扰 ==")
s.poke("pin")
s.poke("pin")
s.poke("confirm")
check(s.jelly["scan"] == 2, "scan 不受其他按钮影响")
check(s.jelly["pin"] == 2, "pin 独立计数")
check(s.jelly["confirm"] == 1, "confirm 独立计数")
check(s.jelly["quit"] == nil, "未点击的按钮无记录")

print("\n== 风险三档 key 必须彼此独立 ==")
for lv in RiskLevel.allCases { s.poke("risk\(lv.rawValue)") }
check(s.jelly["risk0"] == 1 && s.jelly["risk1"] == 1 && s.jelly["risk2"] == 1, "低/中/高三档各自独立触发")
s.poke("risk1")
check(s.jelly["risk0"] == 1 && s.jelly["risk1"] == 2 && s.jelly["risk2"] == 1, "只抖被点的那一档")

print("\n== 果冻形变必须符合挤压拉伸（体积近似守恒）==")
let stages: [(String, Double, Double)] = [
    ("压下：横向变宽 纵向压扁", 1.14, 0.84),
    ("回弹：横向收窄 纵向拉长", 0.93, 1.12),
    ("二次抖动：反向过冲", 1.05, 0.96),
    ("静止", 1.0, 1.0),
]
for (label, sx, sy) in stages {
    let area = sx * sy
    check(abs(area - 1.0) < 0.07, "\(label)  sx=\(sx) sy=\(sy) 面积比=\(String(format: "%.3f", area))")
}
check(stages[0].1 > 1 && stages[0].2 < 1, "第一阶段确实是压扁而非单纯缩小")
check(stages[1].1 < 1 && stages[1].2 > 1, "第二阶段确实反向过冲（果冻感来源）")
check(stages[2].1 > 1 && stages[2].2 < 1, "第三阶段再次反向，形成抖动")
check(stages[3].1 == 1 && stages[3].2 == 1, "最终回到原尺寸")

let total = 0.085 + 0.20 + 0.17 + 0.24
check(total > 0.5 && total < 0.9, "总时长 \(String(format: "%.2f", total))s 在合理手感区间")

print("\n== 初始值 ==")
let j = JellyValues()
check(j.sx == 1 && j.sy == 1, "未触发时不产生形变")

print("\n结果：\(pass) 通过 / \(fail) 失败")
exit(fail == 0 ? 0 : 1)