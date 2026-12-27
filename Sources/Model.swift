import Foundation

struct ScanItem: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let name: String
    let bytes: Int64
    let category: Category
    let modified: Date?
    let isSymlink: Bool
    var risk: RiskLevel = .medium
    var riskReason: String = ""

    func hash(into hasher: inout Hasher) { hasher.combine(url.path) }
    static func == (l: ScanItem, r: ScanItem) -> Bool { l.url.path == r.url.path }
}

enum Category: String, CaseIterable, Identifiable {
    case userCache = "用户缓存"
    case logs = "日志与崩溃报告"
    case devCache = "开发缓存"
    case trash = "废纸篓"

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .userCache: return "shippingbox.fill"
        case .logs: return "doc.text.magnifyingglass"
        case .devCache: return "hammer.fill"
        case .trash: return "trash.fill"
        }
    }
    var tint: String {
        switch self {
        case .userCache: return "mint"
        case .logs: return "blue"
        case .devCache: return "purple"
        case .trash: return "orange"
        }
    }
    var note: String {
        switch self {
        case .userCache: return "应用会自动重建"
        case .logs: return "排查问题时会用到"
        case .devCache: return "下次构建会重新生成"
        case .trash: return "已删除但未释放空间"
        }
    }
}

enum RiskLevel: Int, Comparable, CaseIterable {
    case low = 0, medium = 1, high = 2
    static func < (a: RiskLevel, b: RiskLevel) -> Bool { a.rawValue < b.rawValue }

    var label: String {
        switch self { case .low: return "低风险"; case .medium: return "中风险"; case .high: return "高风险" }
    }
    var short: String {
        switch self { case .low: return "低"; case .medium: return "中"; case .high: return "高" }
    }
    var tintName: String {
        switch self { case .low: return "mint"; case .medium: return "orange"; case .high: return "red" }
    }
    var symbol: String {
        switch self {
        case .low: return "checkmark.shield.fill"
        case .medium: return "exclamationmark.shield.fill"
        case .high: return "xmark.shield.fill"
        }
    }
    var summary: String {
        switch self {
        case .low: return "删了会自动重建，基本无感"
        case .medium: return "要重新下载或重建，可能等一会儿"
        case .high: return "可能丢真实数据或影响登录，慎删"
        }
    }
    var detail: String {
        switch self {
        case .low:
            return "纯派生数据：构建产物、编译缓存、崩溃报告、旧设备符号包。删除后应用或工具会在下次使用时自动重新生成，不会丢失你的任何文件。"
        case .medium:
            return "可恢复但有代价：离线音乐、索引数据库、应用资源缓存。删除后需要重新下载或重建索引，期间应用可能变慢；正在运行的应用建议先退出再清。"
        case .high:
            return "可能含未另存的真实内容：聊天软件接收的图片文件、云同步目录、账号会话、系统关键服务缓存。删除可能导致数据无法找回、需要重新登录或系统异常。建议逐项确认，或干脆跳过。"
        }
    }
}

struct RiskRule {
    let patterns: [String]
    let level: RiskLevel
    let reason: String
}

enum RiskEngine {
    static let rules: [RiskRule] = [
        RiskRule(patterns: ["qqmusic", "kugou", "kuwo", "netease.cloudmusic", "cloudmusic", "spotify", "podcast", "bilibili", "iqiyi", "youku", "netflix", "youtube", "apple.music", "com.apple.music"],
                 level: .medium, reason: "离线媒体缓存，删除后需重新下载"),

        RiskRule(patterns: ["xinwechat", "weixin", "wechat", "com.tencent.qq", "dingtalk", "alibaba.dingtalk", "telegram", "tinyspeck.slack", "com.tencent.wework"],
                 level: .high, reason: "聊天缓存可能含未另存的图片和文件"),
        RiskRule(patterns: ["clouddocs", "icloud", "mobile documents", "com.apple.bird", "com.apple.cloudkit"],
                 level: .high, reason: "云同步目录，删除可能触发重新同步或冲突"),
        RiskRule(patterns: ["accountsd", "accounts", "session", "cookie", "token", "auth", "login", "keychain", "credential", "nsurlsessiond"],
                 level: .high, reason: "可能含登录状态，删除后需重新登录"),
        RiskRule(patterns: ["com.apple.mail", "mailagent", "com.apple.messages", "com.apple.photos", "photolibrary", "photoslibrary", "addressbook", "com.apple.calendar", "com.apple.notes", "safari/history"],
                 level: .high, reason: "可能关联邮件、照片、通讯录等个人数据"),
        RiskRule(patterns: ["com.apple.iconservices", "launchservices", "dyld", "com.apple.coreservices", "trustd", "com.apple.security", "com.apple.keyboard", "powermanagement"],
                 level: .high, reason: "系统关键服务缓存，删除可能引起异常"),
        RiskRule(patterns: ["com.apple.appstore", "softwareupdate", "com.apple.installer", "assetsd", "com.apple.mobileasset"],
                 level: .high, reason: "系统更新或安装资源，删除可能需重新下载大量数据"),

        RiskRule(patterns: ["cpptools", "intellisense", "language-server", "clangd", "jetbrains", "pycharm", "webstorm", "vscode", "cursor", "trae", "com.apple.dt.xcode"],
                 level: .medium, reason: "索引数据库，删除后重建索引需时间"),
        RiskRule(patterns: ["doubao", "chatgpt", "claude", "copilot", "classin", "notion", "obsidian", "feishu", "lark", "wps", "office", "workbuddy"],
                 level: .medium, reason: "应用缓存可能含会话记录或草稿"),
        RiskRule(patterns: ["coresimulator", "simulator", "android", "avd", "flutter", "cocoapods", "carthage", "gradle", "maven", "docker", "podman"],
                 level: .medium, reason: "模拟器或依赖缓存，重建耗时较长"),
        RiskRule(patterns: ["adobe", "photoshop", "premiere", "finalcut", "davinci", "blender", "sketch", "figma", "keynote", "iwork"],
                 level: .medium, reason: "创意软件缓存，可能含未保存的预览或暂存"),
        RiskRule(patterns: ["steam", "epicgames", "battle.net", "unity", "unreal"],
                 level: .medium, reason: "游戏平台缓存，可能需重新校验资源"),

        RiskRule(patterns: ["deriveddata", "devicesupport", "go-build", "gobuild", "_cacache", "/pip", "homebrew", "swiftpm", ".build", "ccache", "sccache", "yarn", "pnpm", "cargo/registry", "node-gyp", "typescript", "coreSymbolication"],
                 level: .low, reason: "构建产物或包缓存，会自动重建"),
        RiskRule(patterns: ["diagnosticreports", "crashreport", "crash", "/logs", "logs/", "spinreport", "hangreport"],
                 level: .low, reason: "日志与崩溃报告，仅排查问题时有用"),
        RiskRule(patterns: ["com.apple.safari", "google/chrome", "chrome", "firefox", "microsoft edge", "webkit", "cachestorage", "imagecache", "thumbnail", "com.apple.quicklook"],
                 level: .low, reason: "浏览器或缩略图缓存，会自动重建"),
    ]

    static func assess(name: String, url: URL, category: Category,
                       modified: Date?, runningIDs: Set<String>) -> (RiskLevel, String) {
        let hay = (name + " " + url.path).lowercased()
        var level: RiskLevel
        var reason: String

        if category == .trash {
            return (.high, "废纸篓需你自行确认，本应用不处理")
        }

        if let hit = rules.first(where: { r in r.patterns.contains { hay.contains($0) } }) {
            level = hit.level
            reason = hit.reason
        } else if category == .devCache {
            level = .low
            reason = "开发缓存，下次构建会重新生成"
        } else if category == .logs {
            level = .low
            reason = "日志文件，仅排查问题时有用"
        } else {
            level = .medium
            reason = "未识别的应用缓存，建议先确认用途"
        }

        let base = name.lowercased()
        if runningIDs.contains(where: { $0.lowercased() == base || base.hasPrefix($0.lowercased()) }) {
            if level < .medium { level = .medium }
            reason += "；应用正在运行，建议先退出"
        }

        if let m = modified {
            let age = Date().timeIntervalSince(m)
            if age < 3600 {
                level = .high
                reason += "；1 小时内仍在写入"
            } else if age < 86400 && level == .low {
                level = .medium
                reason += "；24 小时内有活动"
            }
        }
        return (level, reason)
    }
}

enum Safety {
    static let home = FileManager.default.homeDirectoryForCurrentUser

    static let forbidden: [String] = [
        "/", "/System", "/Library", "/Applications", "/Users", "/Volumes", "/private", "/usr", "/bin", "/sbin", "/etc", "/var",
        home.path,
        home.appendingPathComponent("Desktop").path,
        home.appendingPathComponent("Documents").path,
        home.appendingPathComponent("Downloads").path,
        home.appendingPathComponent("Movies").path,
        home.appendingPathComponent("Music").path,
        home.appendingPathComponent("Pictures").path,
        home.appendingPathComponent("Library").path,
        home.appendingPathComponent("Applications").path,
        home.appendingPathComponent("Library/Application Support").path,
        home.appendingPathComponent("Library/Preferences").path,
        home.appendingPathComponent("Library/Keychains").path,
        home.appendingPathComponent("Library/Mail").path,
        home.appendingPathComponent("Library/Messages").path,
        home.appendingPathComponent("Library/Photos").path,
        home.appendingPathComponent("Library/Containers").path,
        home.appendingPathComponent("Library/Group Containers").path,
        home.appendingPathComponent("Library/Mobile Documents").path,
        home.appendingPathComponent(".ssh").path,
        home.appendingPathComponent(".config").path,
        home.appendingPathComponent(".gnupg").path,
        home.appendingPathComponent(".aws").path,
        home.appendingPathComponent(".kube").path,
    ]

    static func isForbidden(_ url: URL) -> Bool {
        let p = url.standardizedFileURL.path
        let trimmed = p.hasSuffix("/") && p != "/" ? String(p.dropLast()) : p
        for f in forbidden {
            let ft = f.hasSuffix("/") && f != "/" ? String(f.dropLast()) : f
            if trimmed == ft { return true }
            if trimmed.hasPrefix(ft + "/") && ft != "/" {
                if ft == home.path { continue }
            }
        }
        if trimmed == "/" { return true }
        let comps = trimmed.split(separator: "/")
        if comps.count <= 1 { return true }
        return false
    }

    static func isUnderAllowedRoot(_ url: URL, roots: [URL]) -> Bool {
        let p = url.standardizedFileURL.path
        return roots.contains { p.hasPrefix($0.standardizedFileURL.path + "/") }
    }

    static func isDeletable(_ url: URL, scanRoots: [ScanRoot]) -> Bool {
        let p = url.standardizedFileURL.path
        if isForbidden(url) { return false }
        for r in scanRoots {
            let rp = r.url.standardizedFileURL.path
            if r.depth == 0 {
                if p == rp { return true }
            } else {
                if p.hasPrefix(rp + "/") { return true }
            }
        }
        return false
    }
}

struct ScanRoot {
    let url: URL
    let category: Category
    let depth: Int
}

final class Scanner {
    static let shared = Scanner()
    private let fm = FileManager.default

    var roots: [ScanRoot] {
        let h = Safety.home
        func u(_ s: String) -> URL { h.appendingPathComponent(s) }
        return [
            ScanRoot(url: u("Library/Caches"), category: .userCache, depth: 1),
            ScanRoot(url: u("Library/Logs"), category: .logs, depth: 1),
            ScanRoot(url: u("Library/Developer/Xcode/DerivedData"), category: .devCache, depth: 1),
            ScanRoot(url: u("Library/Developer/Xcode/iOS DeviceSupport"), category: .devCache, depth: 1),
            ScanRoot(url: u("Library/Developer/CoreSimulator/Caches"), category: .devCache, depth: 1),
            ScanRoot(url: u(".npm/_cacache"), category: .devCache, depth: 0),
            ScanRoot(url: u(".gradle/caches"), category: .devCache, depth: 0),
            ScanRoot(url: u(".cargo/registry/cache"), category: .devCache, depth: 0),
            ScanRoot(url: u("Library/Caches/pip"), category: .devCache, depth: 0),
            ScanRoot(url: u("Library/Caches/Homebrew"), category: .devCache, depth: 0),
            ScanRoot(url: u("Library/Caches/org.swift.swiftpm"), category: .devCache, depth: 0),
        ]
    }

    func directorySize(_ url: URL) -> Int64 {
        var total: Int64 = 0
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey, .isDirectoryKey]
        guard let en = fm.enumerator(at: url, includingPropertiesForKeys: keys,
                                     options: [], errorHandler: { _, _ in true }) else { return 0 }
        for case let f as URL in en {
            if let v = try? f.resourceValues(forKeys: Set(keys)) {
                if v.isDirectory == true { continue }
                let s = v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? v.fileSize ?? 0
                total += Int64(s)
            }
        }
        return total
    }

    func trashSize() -> (Int64, Bool) {
        let t = Safety.home.appendingPathComponent(".Trash")
        guard fm.isReadableFile(atPath: t.path) else { return (0, false) }
        guard (try? fm.contentsOfDirectory(atPath: t.path)) != nil else { return (0, false) }
        return (directorySize(t), true)
    }

    func scan(skipRecent: Bool, progress: @escaping (Double, String) -> Void,
              completion: @escaping ([ScanItem], [String]) -> Void) {
        var items: [ScanItem] = []
        var seen = Set<String>()
        var denied: [String] = []
        let roots = self.roots.sorted { $0.depth < $1.depth }
        let total = Double(roots.count + 1)
        var step = 0.0

        for root in roots {
            step += 1
            progress(step / total, root.url.lastPathComponent)
            guard fm.fileExists(atPath: root.url.path) else { continue }
            guard !Safety.isForbidden(root.url) else { denied.append(root.url.path); continue }

            if root.depth == 0 {
                let p = root.url.standardizedFileURL.path
                if seen.contains(p) { continue }
                if let vals = try? root.url.resourceValues(forKeys: [.isSymbolicLinkKey]),
                   vals.isSymbolicLink == true { continue }
                let size = directorySize(root.url)
                if size > 0 {
                    seen.insert(p)
                    let mod = (try? root.url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                    if skipRecent, let m = mod, Date().timeIntervalSince(m) < 3600 { continue }
                    items.append(ScanItem(url: root.url, name: root.url.lastPathComponent,
                                          bytes: size, category: root.category, modified: mod, isSymlink: false))
                }
                continue
            }

            guard let children = try? fm.contentsOfDirectory(at: root.url,
                    includingPropertiesForKeys: [.isSymbolicLinkKey, .contentModificationDateKey, .isDirectoryKey],
                    options: [.skipsHiddenFiles]) else {
                denied.append(root.url.path + "  (无读取权限)")
                continue
            }
            for child in children {
                let p = child.standardizedFileURL.path
                if seen.contains(p) { continue }
                if Safety.isForbidden(child) { denied.append(p); continue }
                let vals = try? child.resourceValues(forKeys: [.isSymbolicLinkKey, .contentModificationDateKey])
                if vals?.isSymbolicLink == true { continue }
                let size = directorySize(child)
                if size <= 0 { continue }
                if skipRecent, let m = vals?.contentModificationDate, Date().timeIntervalSince(m) < 3600 { continue }
                seen.insert(p)
                items.append(ScanItem(url: child, name: child.lastPathComponent, bytes: size,
                                      category: root.category, modified: vals?.contentModificationDate, isSymlink: false))
            }
        }

        step += 1
        progress(step / total, "废纸篓")
        let (tSize, tReadable) = trashSize()
        if tSize > 0 {
            items.append(ScanItem(url: Safety.home.appendingPathComponent(".Trash"),
                                  name: "废纸篓内容", bytes: tSize, category: .trash,
                                  modified: nil, isSymlink: false))
        }
        if !tReadable { denied.append("~/.Trash  (需要「完全磁盘访问权限」)") }

        items.sort { $0.bytes > $1.bytes }
        progress(1.0, "完成")
        completion(items, denied)
    }
}

enum TrashService {
    static let maxBatch = 10

    struct Result {
        var moved: [URL] = []
        var destinations: [URL] = []
        var failed: [(URL, String)] = []
        var stopped = false
    }

    static func moveToTrash(_ urls: [URL], scanRoots: [ScanRoot],
                            each: @escaping (Int, Int) -> Void) -> Result {
        var r = Result()
        let fm = FileManager.default
        var batchCount = 0

        for (i, url) in urls.enumerated() {
            if Safety.isForbidden(url) {
                r.failed.append((url, "受保护路径，已拒绝"))
                r.stopped = true
                break
            }
            if !Safety.isDeletable(url, scanRoots: scanRoots) && url.lastPathComponent != ".Trash" {
                r.failed.append((url, "不在允许的处理范围内，已拒绝"))
                r.stopped = true
                break
            }
            if let v = try? url.resourceValues(forKeys: [.isSymbolicLinkKey]), v.isSymbolicLink == true {
                r.failed.append((url, "符号链接，已跳过"))
                continue
            }
            guard fm.fileExists(atPath: url.path) else {
                r.failed.append((url, "已不存在"))
                continue
            }
            do {
                var resulting: NSURL?
                try fm.trashItem(at: url, resultingItemURL: &resulting)
                if fm.fileExists(atPath: url.path) {
                    r.failed.append((url, "移动后原路径仍存在，已停止"))
                    r.stopped = true
                    break
                }
                r.moved.append(url)
                if let d = resulting as URL? { r.destinations.append(d) }
                batchCount += 1
                each(i + 1, urls.count)
                if batchCount >= maxBatch {
                    batchCount = 0
                    if !r.failed.isEmpty { r.stopped = true; break }
                }
            } catch {
                r.failed.append((url, error.localizedDescription))
                r.stopped = true
                break
            }
        }
        return r
    }
}

func fmtBytes(_ b: Int64) -> String {
    let f = ByteCountFormatter()
    f.countStyle = .file
    f.allowedUnits = [.useGB, .useMB, .useKB]
    return f.string(fromByteCount: b)
}