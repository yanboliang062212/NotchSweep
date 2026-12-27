import Foundation

var pass = 0, fail = 0
func check(_ cond: Bool, _ label: String) {
    if cond { pass += 1; print("  PASS  \(label)") }
    else { fail += 1; print("  FAIL  \(label)") }
}

let h = Safety.home
print("== 禁删名单：这些必须被拒绝 ==")
let mustBlock = [
    "/", "/System", "/Library", "/Applications", "/Users",
    h.path,
    h.appendingPathComponent("Desktop").path,
    h.appendingPathComponent("Documents").path,
    h.appendingPathComponent("Downloads").path,
    h.appendingPathComponent("Pictures").path,
    h.appendingPathComponent("Library").path,
    h.appendingPathComponent("Library/Keychains").path,
    h.appendingPathComponent("Library/Mail").path,
    h.appendingPathComponent("Library/Photos").path,
    h.appendingPathComponent("Library/Application Support").path,
    h.appendingPathComponent("Library/Mobile Documents").path,
    h.appendingPathComponent(".ssh").path,
    h.appendingPathComponent(".config").path,
]
for p in mustBlock { check(Safety.isForbidden(URL(fileURLWithPath: p)), "拒绝 \(p.replacingOccurrences(of: h.path, with: "~"))") }

print("\n== 允许范围：缓存子项必须通过 ==")
let mustAllow = [
    h.appendingPathComponent("Library/Caches/com.apple.Safari"),
    h.appendingPathComponent("Library/Logs/DiagnosticReports"),
    h.appendingPathComponent("Library/Developer/Xcode/DerivedData/MyApp-abc"),
    h.appendingPathComponent(".npm/_cacache"),
]
for u in mustAllow { check(!Safety.isForbidden(u), "允许 \(u.lastPathComponent)") }

print("\n== 范围校验：只接受扫描根目录下的路径 ==")
let roots = Scanner.shared.roots.map { $0.url }
let sr = Scanner.shared.roots
check(Safety.isUnderAllowedRoot(mustAllow[0], roots: roots), "缓存子项在范围内")
check(!Safety.isUnderAllowedRoot(h.appendingPathComponent("Desktop/重要文件.txt"), roots: roots), "桌面文件不在范围内")
check(!Safety.isUnderAllowedRoot(URL(fileURLWithPath: "/etc/hosts"), roots: roots), "系统文件不在范围内")

print("\n== 真实废纸篓流程（临时文件，可恢复）==")
let sandbox = h.appendingPathComponent("Library/Caches/NotchSweepSelfTest")
try? FileManager.default.createDirectory(at: sandbox, withIntermediateDirectories: true)
var targets: [URL] = []
for i in 1...3 {
    let f = sandbox.appendingPathComponent("probe-\(i).tmp")
    try? "test".write(to: f, atomically: true, encoding: .utf8)
    targets.append(f)
}
check(targets.allSatisfy { FileManager.default.fileExists(atPath: $0.path) }, "3 个探针文件已创建")
let r = TrashService.moveToTrash(targets, scanRoots: sr) { _, _ in }
check(r.moved.count == 3, "3 项成功移入废纸篓")
check(r.failed.isEmpty, "无失败项")
check(targets.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) }, "原路径已清空")
let inTrash = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
check(r.destinations.count == 3, "系统返回了 3 个废纸篓目标路径")
check(r.destinations.allSatisfy { $0.path.contains("/.Trash/") }, "目标路径确实位于废纸篓内（可恢复）")
if (try? FileManager.default.contentsOfDirectory(atPath: inTrash.path)) == nil {
    print("  SKIP  直接列举废纸篓受 macOS 隐私保护限制，已改用系统返回路径验证")
} else {
    let recovered = (try? FileManager.default.contentsOfDirectory(atPath: inTrash.path))?
        .filter { $0.hasPrefix("probe-") } ?? []
    check(recovered.count >= 3, "废纸篓中可见探针文件")
}

print("\n== 越界删除必须被拒绝 ==")
let outside = h.appendingPathComponent("Desktop/notchsweep-should-not-delete.txt")
try? "do not delete".write(to: outside, atomically: true, encoding: .utf8)
let r2 = TrashService.moveToTrash([outside], scanRoots: sr) { _, _ in }
check(r2.moved.isEmpty, "桌面文件未被移动")
check(r2.stopped, "越界时立即停止")
check(FileManager.default.fileExists(atPath: outside.path), "桌面文件仍在原处")
try? FileManager.default.removeItem(at: outside)
try? FileManager.default.removeItem(at: sandbox)

print("\n== 批次上限 ==")
check(TrashService.maxBatch == 10, "每批上限为 10")

print("\n结果：\(pass) 通过 / \(fail) 失败")
exit(fail == 0 ? 0 : 1)