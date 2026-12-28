import AppKit
import SwiftUI

final class NotchGeometry {
    static func screen() -> NSScreen? {
        if let s = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) { return s }
        return NSScreen.main
    }
    static func notchWidth(_ s: NSScreen) -> CGFloat {
        if let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            let w = s.frame.width - l.width - r.width
            if w > 40 && w < s.frame.width * 0.6 { return w }
        }
        return 190
    }
    static func notchHeight(_ s: NSScreen) -> CGFloat {
        let h = s.safeAreaInsets.top
        return h > 0 ? h : 32
    }
    static func hotZone(_ s: NSScreen) -> NSRect {
        let nw = notchWidth(s), nh = notchHeight(s)
        return NSRect(x: s.frame.midX - nw / 2 - 30, y: s.frame.maxY - nh - 20,
                      width: nw + 60, height: nh + 20)
    }
    static func collapsedFrame(_ s: NSScreen) -> NSRect {
        let nw = notchWidth(s), nh = notchHeight(s)
        return NSRect(x: s.frame.midX - nw / 2, y: s.frame.maxY - nh, width: nw, height: nh)
    }
    static func expandedFrame(_ s: NSScreen, width: CGFloat, height: CGFloat) -> NSRect {
        let h = min(height, s.frame.height - 80)
        return NSRect(x: s.frame.midX - width / 2, y: s.frame.maxY - h, width: width, height: h)
    }
}

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        return frameRect
    }
}

final class NotchController: NSObject {
    static let shared = NotchController()
    let state = AppState()
    var panel: NotchPanel!
    var timer: Timer?
    var expanded = false
    var pinned = false
    var outsideSince: Double?
    var trace = false
    var intent = HoverIntent()

    let collapsedW: CGFloat = 0
    let expandedW: CGFloat = 440
    let expandedH: CGFloat = 532

    func start() {
        guard let s = NotchGeometry.screen() else { return }
        let nw = NotchGeometry.notchWidth(s)
        let nh = NotchGeometry.notchHeight(s)
        state.notchW = nw
        state.notchH = nh

        let frame = NotchGeometry.collapsedFrame(s)
        panel = NotchPanel(contentRect: frame,
                           styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.acceptsMouseMovedEvents = true
        panel.isFloatingPanel = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 2)

        let root = RootView().environmentObject(state)
        let host = NSHostingView(rootView: root)
        host.frame = panel.contentView!.bounds
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.orderFrontRegardless()
        state.panelW = frame.width
        state.panelH = frame.height
        applyFrame()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main) { [weak self] _ in self?.applyFrame() }

        timer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
            self?.track()
        }
        state.onGeometryChange = { [weak self] in self?.applyFrame() }
        state.requestExpand = { [weak self] in self?.setExpanded(true, pin: true) }
        state.requestCollapse = { [weak self] in
            self?.pinned = false
            self?.state.isPinned = false
            self?.setExpanded(false)
        }
        state.requestTogglePin = { [weak self] in self?.togglePin() }
    }

    func togglePin() {
        if pinned {
            pinned = false
            state.isPinned = false
        } else {
            pinned = true
            state.isPinned = true
            setExpanded(true, pin: true)
        }
    }

    func track() {
        guard let s = NotchGeometry.screen(), !state.isBusyModal else { return }
        let m = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        if !expanded {
            outsideSince = nil
            let inside = NotchGeometry.hotZone(s).contains(m)
            if state.guardEnabled {
                let fire = intent.feed(inside: inside, p: CGPoint(x: m.x, y: m.y), t: now)
                if trace {
                    print(String(format: "TRACE t=%.3f inside=%@ m=(%.0f,%.0f) fire=%@",
                                 now, inside ? "Y" : "N", m.x, m.y, fire ? "Y" : "N"))
                }
                if fire { setExpanded(true) }
            } else if inside {
                setExpanded(true)
            }
            return
        }
        guard !pinned else { outsideSince = nil; return }
        if NSEvent.pressedMouseButtons != 0 { outsideSince = nil; return }
        let f = panel.frame.insetBy(dx: -26, dy: -26)
        if f.contains(m) {
            outsideSince = nil
        } else {
            if outsideSince == nil { outsideSince = now }
            if now - outsideSince! >= 0.45 { setExpanded(false) }
        }
    }

    func setExpanded(_ on: Bool, pin: Bool = false) {
        if pin { pinned = true }
        if on == expanded { applyFrame(); return }
        expanded = on
        state.expanded = on
        outsideSince = nil
        if !on {
            intent.noteCollapsed(at: ProcessInfo.processInfo.systemUptime)
        } else {
            intent.clearTracking()
        }
        applyFrame()
    }

    func applyFrame() {
        guard let s = NotchGeometry.screen() else { return }
        let target: NSRect
        if expanded {
            target = NotchGeometry.expandedFrame(s, width: expandedW, height: expandedH)
        } else {
            target = NotchGeometry.collapsedFrame(s)
        }
        state.notchW = NotchGeometry.notchWidth(s)
        state.notchH = NotchGeometry.notchHeight(s)
        state.panelW = target.width
        state.panelH = target.height
        panel.hasShadow = expanded
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = self.expanded ? 0.42 : 0.26
            ctx.timingFunction = self.expanded
                ? CAMediaTimingFunction(controlPoints: 0.16, 0.84, 0.28, 1.0)
                : CAMediaTimingFunction(controlPoints: 0.40, 0.00, 0.90, 0.60)
            ctx.allowsImplicitAnimation = true
            self.panel.animator().setFrame(target, display: true)
        }
    }
}

final class AppState: ObservableObject {
    @Published var items: [ScanItem] = []
    @Published var selected = Set<URL>()
    @Published var scanning = false
    @Published var progress: Double = 0
    @Published var progressLabel = ""
    @Published var denied: [String] = []
    @Published var expanded = false
    @Published var notchW: CGFloat = 190
    @Published var notchH: CGFloat = 32
    @Published var panelW: CGFloat = 216
    @Published var panelH: CGFloat = 32
    @Published var hasScanned = false
    @Published var skipRecent = true
    @Published var showConfirm = false
    @Published var showResult = false
    @Published var resultText = ""
    @Published var resultOK = true
    @Published var working = false
    @Published var workDone = 0
    @Published var workTotal = 0
    @Published var openCategory: Category? = nil
    @Published var showDenied = false
    @Published var showGuide = false
    @Published var lastScan: Date? = nil
    @Published var hovered: URL? = nil
    @Published var hoveredButton: String? = nil
    @Published var jelly: [String: Int] = [:]
    @Published var ripple: [String: Int] = [:]

    func poke(_ key: String) {
        jelly[key, default: 0] += 1
        ripple[key, default: 0] += 1
    }
    @Published var isPinned = false

    @Published var guardEnabled = GuardSettings.enabled {
        didSet { GuardSettings.enabled = guardEnabled }
    }
    @Published var confirmArmed = false
    @Published var holdProgress: Double = 0
    @Published var holdActive = false
    var holdGate = HoldGate()
    var holdTimer: Timer?
    var armWork: DispatchWorkItem?

    var needsHold: Bool { guardEnabled && !selectedHigh.isEmpty }

    func toggleGuard() {
        guardEnabled.toggle()
        if !guardEnabled { confirmArmed = true; cancelHold() }
    }

    func openConfirm() {
        requestExpand?()
        showConfirm = true
        cancelHold()
        armWork?.cancel()
        if guardEnabled {
            confirmArmed = false
            let w = DispatchWorkItem { [weak self] in self?.confirmArmed = true }
            armWork = w
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.60, execute: w)
        } else {
            confirmArmed = true
        }
    }

    func closeConfirm() {
        armWork?.cancel()
        cancelHold()
        showConfirm = false
    }

    func beginHold() {
        guard needsHold, confirmArmed, !working else { return }
        holdGate.begin(ProcessInfo.processInfo.systemUptime)
        holdActive = true
        holdTimer?.invalidate()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            guard let self = self, self.holdActive else { return }
            let t = ProcessInfo.processInfo.systemUptime
            self.holdProgress = self.holdGate.progress(t)
            if self.holdGate.isComplete(t) {
                self.cancelHold()
                self.performTrash()
            }
        }
    }

    func cancelHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        holdGate.cancel()
        holdActive = false
        holdProgress = 0
    }

    var onGeometryChange: (() -> Void)?
    var requestExpand: (() -> Void)?
    var requestCollapse: (() -> Void)?
    var requestTogglePin: (() -> Void)?

    var isBusyModal: Bool { showConfirm || working || showResult || showGuide }

    var total: Int64 { items.reduce(0) { $0 + $1.bytes } }
    var selectedBytes: Int64 { items.filter { selected.contains($0.url) }.reduce(0) { $0 + $1.bytes } }
    var actionable: [ScanItem] { items.filter { $0.category != .trash } }
    var selectedItems: [ScanItem] { items.filter { selected.contains($0.url) } }

    func grouped(_ c: Category) -> [ScanItem] { items.filter { $0.category == c } }
    func categoryBytes(_ c: Category) -> Int64 { grouped(c).reduce(0) { $0 + $1.bytes } }

    func scan() {
        guard !scanning else { return }
        scanning = true
        progress = 0
        selected.removeAll()
        requestExpand?()
        let skip = skipRecent
        DispatchQueue.global(qos: .userInitiated).async {
            Scanner.shared.scan(skipRecent: skip, progress: { p, label in
                DispatchQueue.main.async { self.progress = p; self.progressLabel = label }
            }, completion: { items, denied in
                DispatchQueue.main.async {
                    var runningIDs = Set<String>()
                    for a in NSWorkspace.shared.runningApplications {
                        if let b = a.bundleIdentifier { runningIDs.insert(b) }
                    }
                    self.items = items.map { var it = $0
                        let (lv, why) = RiskEngine.assess(name: it.name, url: it.url, category: it.category,
                                                          modified: it.modified, runningIDs: runningIDs)
                        it.risk = lv; it.riskReason = why
                        return it
                    }
                    self.denied = denied
                    self.scanning = false
                    self.hasScanned = true
                    self.lastScan = Date()
                    if let first = Category.allCases.first(where: { !self.grouped($0).isEmpty }) {
                        self.openCategory = first
                    }
                }
            })
        }
    }

    func toggle(_ u: URL) {
        if selected.contains(u) { selected.remove(u) } else { selected.insert(u) }
    }

    func selectAll() {
        let safe = Set(actionable.filter { $0.risk != .high }.map { $0.url })
        if !safe.isEmpty && selected.isSuperset(of: safe) {
            selected.subtract(safe)
        } else {
            selected.formUnion(safe)
        }
    }

    var allSelected: Bool {
        let safe = Set(actionable.filter { $0.risk != .high }.map { $0.url })
        return !safe.isEmpty && selected.isSuperset(of: safe)
    }

    func count(_ lv: RiskLevel) -> Int { actionable.filter { $0.risk == lv }.count }
    func bytes(_ lv: RiskLevel) -> Int64 { actionable.filter { $0.risk == lv }.reduce(0) { $0 + $1.bytes } }
    var selectedHigh: [ScanItem] { selectedItems.filter { $0.risk == .high && $0.category != .trash } }
    func maxRisk(_ c: Category) -> RiskLevel {
        grouped(c).map { $0.risk }.max() ?? .low
    }
    func riskCount(_ c: Category, _ lv: RiskLevel) -> Int {
        grouped(c).filter { $0.risk == lv }.count
    }

    func performTrash() {
        guard !working else { return }
        if guardEnabled && !confirmArmed { return }
        let targets = selectedItems.filter { $0.category != .trash }.map { $0.url }
        guard !targets.isEmpty else { return }
        armWork?.cancel()
        cancelHold()
        showConfirm = false
        working = true
        workDone = 0
        workTotal = targets.count
        let sr = Scanner.shared.roots
        DispatchQueue.global(qos: .userInitiated).async {
            let r = TrashService.moveToTrash(targets, scanRoots: sr) { done, total in
                DispatchQueue.main.async { self.workDone = done; self.workTotal = total }
            }
            DispatchQueue.main.async {
                self.working = false
                let freed = self.items.filter { r.moved.contains($0.url) }.reduce(Int64(0)) { $0 + $1.bytes }
                var msg = "已移到废纸篓 \(r.moved.count) 项，约 \(fmtBytes(freed))。\n可在 Finder 废纸篓里「放回原处」恢复。"
                if !r.failed.isEmpty {
                    msg += "\n\n\(r.failed.count) 项未处理："
                    for (u, e) in r.failed.prefix(4) { msg += "\n· \(u.lastPathComponent)：\(e)" }
                    if r.stopped { msg += "\n\n检测到异常已立即停止，其余项目未触碰。" }
                }
                self.resultText = msg
                self.resultOK = r.failed.isEmpty
                self.showResult = true
                for u in r.moved { self.selected.remove(u) }
                self.items.removeAll { r.moved.contains($0.url) }
            }
        }
    }

    func revealTrash() {
        NSWorkspace.shared.open(Safety.home.appendingPathComponent(".Trash"))
    }

    func quit() { NSApp.terminate(nil) }
}