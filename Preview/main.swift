import AppKit
import SwiftUI

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

func sample() -> AppState {
    let s = AppState()
    let h = Safety.home
    func it(_ n: String, _ gb: Double, _ c: Category, _ days: Double) -> ScanItem {
        ScanItem(url: h.appendingPathComponent("Library/Caches/\(n)"), name: n,
                 bytes: Int64(gb * 1024 * 1024 * 1024), category: c,
                 modified: Date().addingTimeInterval(-days * 86400), isSymlink: false)
    }
    s.items = [
        it("com.apple.Safari", 2.4, .userCache, 3),
        it("com.google.Chrome", 1.8, .userCache, 2),
        it("com.tencent.xinWeChat", 1.1, .userCache, 9),
        it("com.apple.dt.Xcode", 0.62, .userCache, 14),
        it("Homebrew", 0.44, .userCache, 21),
        it("DerivedData", 5.2, .devCache, 5),
        it("iOS DeviceSupport", 3.1, .devCache, 40),
        it("_cacache", 1.4, .devCache, 12),
        it("CoreSimulator", 0.9, .devCache, 30),
        it("DiagnosticReports", 0.28, .logs, 6),
        it("com.apple.CloudDocs", 0.12, .logs, 2),
        ScanItem(url: h.appendingPathComponent(".Trash"), name: "废纸篓内容",
                 bytes: Int64(3.6 * 1024 * 1024 * 1024), category: .trash, modified: nil, isSymlink: false),
    ]
    s.items = s.items.map { var i = $0
        let (l, r) = RiskEngine.assess(name: i.name, url: i.url, category: i.category,
                                       modified: i.modified, runningIDs: ["com.google.Chrome"])
        i.risk = l; i.riskReason = r; return i
    }
    s.hasScanned = true
    s.expanded = true
    s.panelW = 440
    s.panelH = 532
    s.notchW = 185
    s.notchH = 33.5
    s.openCategory = .userCache
    s.selected = Set(s.items.prefix(2).map { $0.url })
    s.denied = ["~/.Trash  (需要「完全磁盘访问权限」)"]
    return s
}

func render(_ view: some View, w: CGFloat, h: CGFloat, to path: String) {
    let host = NSHostingView(rootView: view)
    host.frame = NSRect(x: 0, y: 0, width: w, height: h)
    host.layoutSubtreeIfNeeded()
    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
        print("无法创建位图"); return
    }
    host.cacheDisplay(in: host.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        print("无法编码 PNG"); return
    }
    try? data.write(to: URL(fileURLWithPath: path))
    print("已渲染 \(path)  (\(Int(w))x\(Int(h)))")
}

let s = sample()
render(RootView().environmentObject(s), w: 440, h: 532, to: "/tmp/ui_expanded.png")

let s2 = sample()
s2.openCategory = .devCache
s2.selected = Set(s2.items.filter { $0.category != .trash }.map { $0.url })
render(RootView().environmentObject(s2), w: 440, h: 532, to: "/tmp/ui_allselected.png")

let s3 = sample()
s3.showConfirm = true
s3.confirmArmed = true
s3.selected = Set(s3.items.filter { $0.category != .trash }.prefix(4).map { $0.url })
render(RootView().environmentObject(s3), w: 440, h: 532, to: "/tmp/ui_confirm.png")

let s4 = AppState()
s4.expanded = true; s4.panelW = 440; s4.panelH = 532
render(RootView().environmentObject(s4), w: 440, h: 532, to: "/tmp/ui_empty.png")

let s5 = sample()
s5.showGuide = true
render(RootView().environmentObject(s5), w: 440, h: 532, to: "/tmp/ui_guide.png")

let s6 = sample()
s6.showConfirm = true
s6.confirmArmed = true
s6.selected = Set(s6.items.filter { $0.category != .trash }.prefix(3).map { $0.url })
s6.selected.insert(s6.items.first { $0.name == "com.tencent.xinWeChat" }!.url)
render(RootView().environmentObject(s6), w: 440, h: 532, to: "/tmp/ui_confirm_high.png")
func viewImage(_ view: some View, w: CGFloat, h: CGFloat) -> NSImage? {
    let host = NSHostingView(rootView: view)
    host.frame = NSRect(x: 0, y: 0, width: w, height: h)
    host.layoutSubtreeIfNeeded()
    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
    host.cacheDisplay(in: host.bounds, to: rep)
    let img = NSImage(size: NSSize(width: w, height: h))
    img.addRepresentation(rep)
    return img
}

func composite(panelW: CGFloat, panelH: CGFloat, state: AppState, to path: String, label: String) {
    let W: CGFloat = 900, H: CGFloat = panelH + 120
    let notchW: CGFloat = 185, notchH: CGFloat = 33.5
    let img = NSImage(size: NSSize(width: W, height: H))
    img.lockFocus()
    let ctx = NSGraphicsContext.current!.cgContext

    ctx.setFillColor(NSColor(calibratedRed: 0.36, green: 0.42, blue: 0.55, alpha: 1).cgColor)
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    ctx.setFillColor(NSColor(calibratedWhite: 1, alpha: 0.16).cgColor)
    ctx.fill(CGRect(x: 0, y: H - notchH, width: W, height: notchH))

    let nx = (W - notchW) / 2
    let notchPath = NSBezierPath(roundedRect: CGRect(x: nx, y: H - notchH, width: notchW, height: notchH + 14),
                                 xRadius: 9, yRadius: 9).cgPath
    ctx.addPath(notchPath)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()

    ctx.setFillColor(NSColor.white.withAlphaComponent(0.75).cgColor)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 12, weight: .medium),
        .foregroundColor: NSColor.white.withAlphaComponent(0.85)
    ]
    ("文件  编辑  显示" as NSString).draw(at: CGPoint(x: 24, y: H - notchH + 11), withAttributes: attrs)
    ("16:36" as NSString).draw(at: CGPoint(x: W - 70, y: H - notchH + 11), withAttributes: attrs)

    if let p = viewImage(RootView().environmentObject(state), w: panelW, h: panelH) {
        p.draw(in: CGRect(x: (W - panelW) / 2, y: H - panelH, width: panelW, height: panelH))
    }

    let la: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
        .foregroundColor: NSColor.white
    ]
    (label as NSString).draw(at: CGPoint(x: 24, y: 20), withAttributes: la)

    img.unlockFocus()
    if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
       let d = rep.representation(using: .png, properties: [:]) {
        try? d.write(to: URL(fileURLWithPath: path))
        print("已合成 \(path)")
    }
}

let c1 = AppState()
c1.expanded = false; c1.notchW = 185; c1.notchH = 33.5
c1.panelW = 185; c1.panelH = 33.5
composite(panelW: 185, panelH: 33.5, state: c1, to: "/tmp/fuse_collapsed.png", label: "收起：与刘海完全等宽等高，零额外占用")

let c2 = AppState()
c2.expanded = false; c2.notchW = 185; c2.notchH = 33.5
c2.panelW = 185; c2.panelH = 33.5
c2.hasScanned = true
c2.items = [ScanItem(url: URL(fileURLWithPath: "/tmp/x"), name: "x", bytes: 19_000_000_000,
                     category: .userCache, modified: nil, isSymlink: false)]
composite(panelW: 185, panelH: 33.5, state: c2, to: "/tmp/fuse_idle.png", label: "收起：无任何额外像素，完全隐形")

let c3 = sample()
composite(panelW: 440, panelH: 532, state: c3, to: "/tmp/fuse_expanded.png", label: "悬停展开：从刘海向下生长，顶边齐平无接缝")
