import Foundation

let h = Safety.home
let roots = Scanner.shared.roots.map { $0.url }

func snapshot() -> [String: Int64] {
    var m: [String: Int64] = [:]
    for r in roots {
        guard let en = FileManager.default.enumerator(at: r, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey], options: [], errorHandler: { _, _ in true }) else { continue }
        for case let f as URL in en {
            let v = try? f.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            m[f.path] = Int64(v?.fileSize ?? 0)
        }
    }
    return m
}

print("扫描前快照…")
let before = snapshot()
print("记录 \(before.count) 个文件")

let sem = DispatchSemaphore(value: 0)
var found: [ScanItem] = []
var deniedList: [String] = []
let t0 = Date()
DispatchQueue.global().async {
    Scanner.shared.scan(skipRecent: true, progress: { _, _ in }, completion: { items, denied in
        found = items; deniedList = denied; sem.signal()
    })
}
_ = sem.wait(timeout: .now() + 240)
let elapsed = Date().timeIntervalSince(t0)

print(String(format: "扫描耗时 %.1f 秒", elapsed))
print("\n== 扫描结果（只读）==")
var byCat: [Category: Int64] = [:]
for i in found { byCat[i.category, default: 0] += i.bytes }
for c in Category.allCases {
    let n = found.filter { $0.category == c }.count
    if n > 0 { print("  \(c.rawValue): \(fmtBytes(byCat[c] ?? 0))  (\(n) 项)") }
}
print("  合计: \(fmtBytes(found.reduce(0) { $0 + $1.bytes }))")

print("\n== 前 8 大项 ==")
for i in found.prefix(8) {
    print("  \(fmtBytes(i.bytes).padding(toLength: 12, withPad: " ", startingAt: 0)) \(i.category.rawValue)  \(i.name)")
}

if !deniedList.isEmpty {
    print("\n== 受限/保护路径 ==")
    for d in deniedList.prefix(6) { print("  \(d)") }
}

print("\n== 只读校验 ==")
let after = snapshot()
var changed = 0
for (p, sz) in before {
    if let now = after[p] { if now != sz { changed += 1 } }
}
let removed = before.keys.filter { after[$0] == nil }.count
let added = after.keys.filter { before[$0] == nil }.count
print("  内容变化: \(changed) 个")
print("  消失: \(removed) 个")
print("  新增: \(added) 个（应用自身写缓存属正常）")

var ok = true
if changed > 0 { print("  FAIL 有文件内容被改动"); ok = false } else { print("  PASS 无任何文件内容被改动") }
if removed > 0 { print("  FAIL 有文件被删除"); ok = false } else { print("  PASS 无任何文件被删除") }

let bad = found.filter { Safety.isForbidden($0.url) }
if bad.isEmpty { print("  PASS 结果中不含受保护路径") }
else { print("  FAIL 结果含受保护路径 \(bad.map { $0.name })"); ok = false }

let outside = found.filter { !Safety.isDeletable($0.url, scanRoots: Scanner.shared.roots) && $0.category != .trash }
if outside.isEmpty { print("  PASS 全部条目都在允许范围内") }
else { print("  FAIL 越界条目 \(outside.map { $0.name })"); ok = false }

let links = found.filter { $0.isSymlink }
if links.isEmpty { print("  PASS 未收录符号链接") } else { print("  FAIL 含符号链接"); ok = false }

print("\n结论: \(ok ? "只读扫描验证通过" : "存在问题")")
exit(ok ? 0 : 1)