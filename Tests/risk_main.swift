import Foundation
import AppKit

var pass = 0, fail = 0
func check(_ c: Bool, _ l: String) {
    if c { pass += 1; print("  PASS  \(l)") } else { fail += 1; print("  FAIL  \(l)") }
}

func mk(_ n: String, _ c: Category, days: Double, gb: Double = 1) -> ScanItem {
    ScanItem(url: Safety.home.appendingPathComponent("Library/Caches/\(n)"), name: n,
             bytes: Int64(gb * 1024 * 1024 * 1024), category: c,
             modified: Date().addingTimeInterval(-days * 86400), isSymlink: false)
}
func lv(_ i: ScanItem, running: Set<String> = []) -> RiskLevel {
    RiskEngine.assess(name: i.name, url: i.url, category: i.category, modified: i.modified, runningIDs: running).0
}

print("== 高风险识别 ==")
check(lv(mk("com.tencent.xinWeChat", .userCache, days: 30)) == .high, "微信缓存 → 高风险")
check(lv(mk("com.apple.CloudDocs", .userCache, days: 30)) == .high, "iCloud 云盘 → 高风险")
check(lv(mk("com.apple.iconservices", .userCache, days: 30)) == .high, "系统图标服务 → 高风险")
check(lv(mk("AccountsSession", .userCache, days: 30)) == .high, "账号会话 → 高风险")
check(lv(mk("com.apple.mail", .userCache, days: 30)) == .high, "邮件 → 高风险")

print("\n== 中风险识别 ==")
check(lv(mk("com.spotify.client", .userCache, days: 30)) == .medium, "Spotify 离线缓存 → 中风险")
check(lv(mk("vscode-cpptools", .userCache, days: 30)) == .medium, "cpptools 索引 → 中风险")
check(lv(mk("Doubao", .userCache, days: 30)) == .medium, "豆包 → 中风险")
check(lv(mk("SomeUnknownApp", .userCache, days: 30)) == .medium, "未识别缓存 → 保守中风险")

print("\n== 低风险识别 ==")
check(lv(mk("go-build", .userCache, days: 30)) == .low, "go-build → 低风险")
check(lv(mk("Homebrew", .userCache, days: 30)) == .low, "Homebrew → 低风险")
check(lv(mk("DerivedData", .devCache, days: 30)) == .low, "DerivedData → 低风险")
check(lv(mk("DiagnosticReports", .logs, days: 30)) == .low, "崩溃报告 → 低风险")
check(lv(mk("com.apple.Safari", .userCache, days: 30)) == .low, "Safari 缓存 → 低风险")

print("\n== 动态上调 ==")
check(lv(mk("go-build", .userCache, days: 30), running: ["go-build"]) == .medium, "运行中 → 升为中风险")
check(lv(mk("go-build", .userCache, days: 0.5)) == .medium, "24 小时内活动 → 低升中")
check(lv(mk("go-build", .userCache, days: 0.02)) == .high, "1 小时内写入 → 直接高风险")

print("\n== 全选必须排除高风险 ==")
let s = AppState()
s.items = [
    mk("go-build", .userCache, days: 30),
    mk("com.apple.Safari", .userCache, days: 30),
    mk("com.spotify.client", .userCache, days: 30),
    mk("com.tencent.xinWeChat", .userCache, days: 30),
    mk("com.apple.CloudDocs", .userCache, days: 30),
]
s.items = s.items.map { var i = $0
    let (l, r) = RiskEngine.assess(name: i.name, url: i.url, category: i.category, modified: i.modified, runningIDs: [])
    i.risk = l; i.riskReason = r; return i
}
s.selectAll()
check(s.selected.count == 3, "全选只选中 3 项（低+中）")
check(s.selectedHigh.isEmpty, "全选中不含高风险")
check(!s.selected.contains(Safety.home.appendingPathComponent("Library/Caches/com.tencent.xinWeChat")), "微信未被全选")
check(!s.selected.contains(Safety.home.appendingPathComponent("Library/Caches/com.apple.CloudDocs")), "iCloud 未被全选")
s.selectAll()
check(s.selected.isEmpty, "再次全选可取消")

print("\n== 真实数据风险分布 ==")
let sem = DispatchSemaphore(value: 0)
var real: [ScanItem] = []
DispatchQueue.global().async {
    Scanner.shared.scan(skipRecent: true, progress: { _, _ in }, completion: { items, _ in
        real = items; sem.signal()
    })
}
_ = sem.wait(timeout: .now() + 240)
var running = Set<String>()
for a in NSWorkspace.shared.runningApplications { if let b = a.bundleIdentifier { running.insert(b) } }
real = real.map { var i = $0
    let (l, r) = RiskEngine.assess(name: i.name, url: i.url, category: i.category, modified: i.modified, runningIDs: running)
    i.risk = l; i.riskReason = r; return i
}
for l in RiskLevel.allCases {
    let f = real.filter { $0.risk == l && $0.category != .trash }
    let b = f.reduce(Int64(0)) { $0 + $1.bytes }
    print("  \(l.label): \(f.count) 项, \(fmtBytes(b))")
}
print("\n  高风险明细（前 10）:")
for i in real.filter({ $0.risk == .high }).prefix(10) {
    print("    \(fmtBytes(i.bytes).padding(toLength: 11, withPad: " ", startingAt: 0)) \(i.name)")
    print("      → \(i.riskReason)")
}
check(real.allSatisfy { !$0.riskReason.isEmpty }, "每一项都有风险说明")


print("\n== 误判回归 ==")
check(lv(mk("com.tencent.QQMusicMac", .userCache, days: 30)) == .medium, "QQ音乐 → 中风险（不再误判为聊天）")
check(lv(mk("com.tencent.workbuddy.mac", .userCache, days: 30)) == .medium, "WorkBuddy → 中风险（不再误判为系统服务）")
check(lv(mk("com.adobe.Photoshop", .userCache, days: 30)) == .medium, "Photoshop → 中风险（不再误判为照片库）")
check(lv(mk("com.apple.iWork.Keynote", .userCache, days: 30)) == .medium, "Keynote → 中风险（不再误判为备忘录）")
check(lv(mk("com.tencent.xinWeChat", .userCache, days: 30)) == .high, "微信仍为高风险")
check(lv(mk("com.apple.Photos", .userCache, days: 30)) == .high, "照片库仍为高风险")
check(lv(mk("com.apple.Notes", .userCache, days: 30)) == .high, "备忘录仍为高风险")

print("\n结果：\(pass) 通过 / \(fail) 失败")
exit(fail == 0 ? 0 : 1)