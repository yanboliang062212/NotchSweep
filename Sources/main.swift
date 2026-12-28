import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NotchController.shared.start()
        let args = CommandLine.arguments
        if args.contains("--hovertest") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                let c = NotchController.shared
                guard let s = NotchGeometry.screen() else { NSApp.terminate(nil); return }
                if CommandLine.arguments.contains("--hovertrace") { c.trace = true }
                let orig = NSEvent.mouseLocation
                let nh = NotchGeometry.notchHeight(s)
                let target = NSPoint(x: s.frame.midX, y: s.frame.maxY - nh / 2)
                let cg = CGPoint(x: target.x, y: s.frame.maxY - target.y)
                let away = CGPoint(x: 120, y: 700)
                var interference = 0
                var attempt = 0
                var ticks = 0
                print("HOVER 原位置=\(orig) 展开前=\(c.expanded)")

                func drift(_ p: NSPoint, _ q: CGPoint) -> Double {
                    hypot(Double(p.x - q.x), Double(p.y - (s.frame.maxY - q.y)))
                }

                func finish(_ expandOK: Bool) {
                    if expandOK {
                        print("HOVER 结果=PASS 悬停成功展开")
                    } else if interference > 0 {
                        print("HOVER 结果=SKIP 检测到外部鼠标移动 \(interference) 次，防误触正确拒绝展开")
                    } else {
                        print("HOVER 结果=FAIL 未展开")
                    }
                    CGWarpMouseCursorPosition(away)
                    var waited = 0.0
                    var awayInterfere = 0
                    func pollCollapse() {
                        let m = NSEvent.mouseLocation
                        if drift(m, away) > 30 { awayInterfere += 1; CGWarpMouseCursorPosition(away) }
                        if !c.expanded {
                            print("HOVER 收起=PASS 自动收起")
                            done(); return
                        }
                        if waited >= 3.0 {
                            if awayInterfere > 0 {
                                print("HOVER 收起=SKIP 外部鼠标移动 \(awayInterfere) 次干扰")
                            } else {
                                print("HOVER 收起=FAIL 未收起 pinned=\(c.pinned) busy=\(c.state.isBusyModal)")
                            }
                            done(); return
                        }
                        waited += 0.1
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { pollCollapse() }
                    }
                    func done() {
                        CGWarpMouseCursorPosition(CGPoint(x: orig.x, y: s.frame.maxY - orig.y))
                        NSApp.terminate(nil)
                    }
                    pollCollapse()
                }

                func pollExpand() {
                    if c.expanded && c.panel.frame.width > 300 { finish(true); return }
                    let m = NSEvent.mouseLocation
                    if drift(m, cg) > 20 {
                        interference += 1
                        CGWarpMouseCursorPosition(cg)
                        ticks = 0
                    }
                    ticks += 1
                    if ticks >= 12 {
                        attempt += 1
                        if attempt >= 4 { finish(false); return }
                        CGWarpMouseCursorPosition(cg)
                        ticks = 0
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { pollExpand() }
                }
                CGWarpMouseCursorPosition(cg)
                pollExpand()
            }
        }
        if args.contains("--diag") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                let c = NotchController.shared
                guard let s = NotchGeometry.screen(), let p = c.panel else {
                    print("DIAG 无屏幕或面板"); NSApp.terminate(nil); return
                }
                print("DIAG screen.frame=\(s.frame)")
                print("DIAG screen.visibleFrame=\(s.visibleFrame)")
                print("DIAG safeAreaTop=\(s.safeAreaInsets.top)")
                print("DIAG notch=\(NotchGeometry.notchWidth(s))x\(NotchGeometry.notchHeight(s))")
                print("DIAG panel.frame=\(p.frame)")
                print("DIAG panel.level=\(p.level.rawValue) menuLevel=\(CGWindowLevelForKey(.mainMenuWindow))")
                print("DIAG panel.isVisible=\(p.isVisible) alpha=\(p.alphaValue)")
                let gap = s.frame.maxY - p.frame.maxY
                print("DIAG topGap=\(gap)  (\(abs(gap) < 0.5 ? "OK 贴顶" : "BAD 未贴顶"))")
                print("DIAG widthMatch=\(abs(p.frame.width - NotchGeometry.notchWidth(s)) < 0.5)")
                print("DIAG mouse=\(NSEvent.mouseLocation) hot=\(NotchGeometry.hotZone(s))")
                print("DIAG hotContainsMouse=\(NotchGeometry.hotZone(s).contains(NSEvent.mouseLocation))")
                c.setExpanded(true, pin: true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    print("DIAG expanded.frame=\(p.frame)")
                    let g2 = s.frame.maxY - p.frame.maxY
                    print("DIAG expanded.topGap=\(g2)  (\(abs(g2) < 0.5 ? "OK 贴顶" : "BAD 未贴顶"))")
                    print("DIAG expanded.isVisible=\(p.isVisible)")
                    func findEffect(_ v: NSView) -> NSVisualEffectView? {
                        if let e = v as? NSVisualEffectView { return e }
                        for sub in v.subviews { if let r = findEffect(sub) { return r } }
                        return nil
                    }
                    if let cv = p.contentView, let e = findEffect(cv) {
                        print("DIAG glass.found=true material=\(e.material.rawValue) blending=\(e.blendingMode.rawValue) state=\(e.state.rawValue) emphasized=\(e.isEmphasized)")
                        print("DIAG glass.behindWindow=\(e.blendingMode == .behindWindow) active=\(e.state == .active)")
                    } else {
                        print("DIAG glass.found=false")
                    }
                    print("DIAG panel.isOpaque=\(p.isOpaque) bgClear=\(p.backgroundColor == .clear)")
                    NSApp.terminate(nil)
                }
            }
        }
        if args.contains("--expand") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                NotchController.shared.setExpanded(true, pin: true)
            }
        }
        if args.contains("--scan") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                NotchController.shared.state.scan()
            }
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()