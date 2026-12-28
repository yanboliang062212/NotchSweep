import SwiftUI
import AppKit

extension Color {
    static let mintAccent = Color(red: 0.32, green: 0.92, blue: 0.76)
    static let panelInk = Color.black
    func tint(_ name: String) -> Color {
        switch name {
        case "mint": return .mintAccent
        case "blue": return Color(red: 0.42, green: 0.72, blue: 1.0)
        case "purple": return Color(red: 0.72, green: 0.60, blue: 1.0)
        case "orange": return Color(red: 1.0, green: 0.72, blue: 0.38)
        case "red": return Color(red: 1.0, green: 0.45, blue: 0.45)
        default: return .white
        }
    }
}

struct RiskBadge: View {
    let level: RiskLevel
    var compact: Bool = false
    var body: some View {
        Text(compact ? level.short : level.label)
            .font(.system(size: compact ? 9 : 9.5, weight: .semibold))
            .foregroundStyle(Color.white.tint(level.tintName))
            .padding(.horizontal, compact ? 5 : 7)
            .padding(.vertical, compact ? 2 : 3)
            .background(Color.white.tint(level.tintName).opacity(0.16),
                        in: RoundedRectangle(cornerRadius: 5))
    }
}

struct GlassBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .active
        v.isEmphasized = true
        v.appearance = NSAppearance(named: .darkAqua)
        v.wantsLayer = true
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .active
        v.isEmphasized = true
        v.appearance = NSAppearance(named: .darkAqua)
    }
}

struct LiquidGlass: View {
    var shape: UnevenRoundedRectangle
    var tint: Double = 0.80
    var body: some View {
        ZStack {
            GlassBackground()
            Color.black.opacity(tint)
            LinearGradient(colors: [Color.white.opacity(0.05), Color.clear],
                           startPoint: .top, endPoint: .center)
        }
        .clipShape(shape)
        .overlay {
            shape.stroke(
                LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0.06)],
                               startPoint: .top, endPoint: .bottom),
                lineWidth: 0.8)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var s: AppState

    var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: s.expanded ? 15 : 0,
                               bottomLeadingRadius: s.expanded ? 34 : 9,
                               bottomTrailingRadius: s.expanded ? 34 : 9,
                               topTrailingRadius: s.expanded ? 15 : 0,
                               style: .continuous)
    }

    var body: some View {
        ZStack(alignment: .top) {
            if s.expanded {
                LiquidGlass(shape: shape)
            } else {
                shape.fill(Color.panelInk)
            }

            if s.expanded {
                ExpandedView()
                    .transition(.riseIn)
            } else {
                CollapsedView()
                    .transition(.opacity)
            }
        }
        .frame(width: s.panelW, height: s.panelH)
        .animation(s.expanded ? .easeOut(duration: 0.34) : .easeIn(duration: 0.22), value: s.expanded)
        .preferredColorScheme(.dark)
    }
}

struct CollapsedView: View {
    @EnvironmentObject var s: AppState
    var body: some View {
        Rectangle()
            .fill(Color.clear)
            .contentShape(Rectangle())
            .frame(height: s.notchH)
            .onTapGesture { s.requestExpand?() }
    }
}

struct ExpandedView: View {
    @EnvironmentObject var s: AppState

    var body: some View {
        VStack(spacing: 0) {
            header
            hero
            Divider().overlay(Color.white.opacity(0.07)).padding(.horizontal, 20)
            Group {
                if s.hasScanned {
                    VStack(spacing: 0) {
                        controls
                        riskStrip
                        list
                        footer
                    }
                    .transition(.riseIn)
                } else {
                    emptyState
                        .transition(.riseIn)
                }
            }
            .animation(s.hasScanned ? .easeOut(duration: 0.34) : .easeIn(duration: 0.22), value: s.hasScanned)
        }
        .frame(width: s.panelW, height: s.panelH)
        .overlay {
            ZStack {
                if s.showGuide { GuideSheet().transition(.opacity) }
                if s.showConfirm { ConfirmSheet().transition(.opacity) }
                if s.working { WorkingSheet().transition(.opacity) }
                if s.showResult { ResultSheet().transition(.opacity) }
            }
            .animation(s.showGuide ? .easeOut(duration: 0.34) : .easeIn(duration: 0.22), value: s.showGuide)
            .animation(s.showConfirm ? .easeOut(duration: 0.34) : .easeIn(duration: 0.22), value: s.showConfirm)
            .animation(s.working ? .easeOut(duration: 0.28) : .easeIn(duration: 0.20), value: s.working)
            .animation(s.showResult ? .easeOut(duration: 0.34) : .easeIn(duration: 0.22), value: s.showResult)
        }
    }

    var riskStrip: some View {
        HStack(spacing: 7) {
            ForEach(RiskLevel.allCases, id: \.rawValue) { lv in
                Button {
                    let urls = Set(s.actionable.filter { $0.risk == lv }.map { $0.url })
                    if urls.isEmpty { return }
                    if s.selected.isSuperset(of: urls) { s.selected.subtract(urls) }
                    else { s.selected.formUnion(urls) }
                    s.requestExpand?()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Circle().fill(Color.white.tint(lv.tintName)).frame(width: 5, height: 5)
                            Text(lv.label)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.8))
                            Spacer(minLength: 0)
                            Text("\(s.count(lv))")
                                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.white.tint(lv.tintName))
                        }
                        Text(fmtBytes(s.bytes(lv)))
                            .font(.system(size: 9, design: .rounded))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                    .padding(.horizontal, 9).padding(.vertical, 7)
                    .frame(maxWidth: .infinity)
                }.buttonStyle(GlassButton(state: s, key: "risk\(lv.rawValue)",
                                          tint: Color.white.tint(lv.tintName), fill: 0.15, radius: 10))
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles.rectangle.stack.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.mintAccent)
            Text("净岛")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
            Text("NotchSweep")
                .font(.system(size: 10, weight: .regular, design: .rounded))
                .foregroundStyle(.white.opacity(0.32))
            Spacer()
            Button { s.showGuide = true; s.requestExpand?() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 10, weight: .medium))
                    Text("风险指南")
                        .font(.system(size: 10.5, weight: .medium))
                }
                .foregroundStyle(Color.mintAccent.opacity(0.95))
                .padding(.horizontal, 10).padding(.vertical, 5)
            }.buttonStyle(GlassButton(state: s, key: "guide", tint: .mintAccent, fill: 0.15, kind: .capsule))
            Button { s.toggleGuard() } label: {
                Image(systemName: s.guardEnabled ? "hand.raised.fill" : "hand.raised.slash")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(s.guardEnabled ? Color.mintAccent : .white.opacity(0.40))
                    .frame(width: 28, height: 24)
            }.buttonStyle(GlassButton(state: s, key: "guard",
                                      tint: s.guardEnabled ? .mintAccent : .white,
                                      fill: s.guardEnabled ? 0.18 : 0.07, radius: 8))
            .help(s.guardEnabled
                  ? "防误触已开：需停留才展开、确认有延迟、高风险需长按。点击关闭"
                  : "防误触已关：扫过即展开、确认无延迟。点击开启")
            Button { s.requestTogglePin?() } label: {
                Image(systemName: s.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(s.isPinned ? Color.mintAccent : .white.opacity(0.45))
                    .frame(width: 28, height: 24)
            }.buttonStyle(GlassButton(state: s, key: "pin", tint: s.isPinned ? .mintAccent : .white,
                                      fill: s.isPinned ? 0.20 : 0.09, radius: 8))
            .help(s.isPinned ? "取消钉住（移开鼠标后自动收起）" : "钉住面板，移开鼠标也不收起")
            Button { s.quit() } label: {
                Image(systemName: "power")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 28, height: 24)
            }.buttonStyle(GlassButton(state: s, key: "quit", radius: 8))
            .help("退出净岛")
            Button { s.requestCollapse?() } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 28, height: 24)
            }.buttonStyle(GlassButton(state: s, key: "collapse", radius: 8))
        }
        .padding(.horizontal, 20)
        .padding(.top, s.notchH + 8)
        .padding(.bottom, 10)
    }

    var hero: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(s.hasScanned ? fmtBytes(s.total) : "—")
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .foregroundStyle(s.hasScanned ? Color.white : Color.white.opacity(0.22))
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.5, dampingFraction: 0.9), value: s.total)
                Text(heroCaption)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.42))
            }
            Spacer()
            scanButton
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
    }

    var heroCaption: String {
        if s.scanning { return "正在扫描 · \(s.progressLabel)" }
        if !s.hasScanned { return "尚未扫描 · 只读，不会改动任何文件" }
        let n = s.actionable.count
        var t = "可释放空间 · \(n) 项可处理"
        if s.categoryBytes(.trash) > 0 { t += " · 废纸篓另计" }
        return t
    }

    var scanButton: some View {
        Button { s.scan() } label: {
            ZStack {
                Color.clear.frame(width: 52, height: 52)
                if s.scanning {
                    Circle()
                        .trim(from: 0, to: s.progress)
                        .stroke(Color.mintAccent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .frame(width: 44, height: 44)
                        .rotationEffect(.degrees(-90))
                    Text("\(Int(s.progress * 100))")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                } else {
                    Circle()
                        .stroke(Color.mintAccent.opacity(0.35), lineWidth: 2)
                        .frame(width: 44, height: 44)
                    Image(systemName: s.hasScanned ? "arrow.clockwise" : "magnifyingglass")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.mintAccent)
                }
            }
        }
        .buttonStyle(GlassButton(state: s, key: "scan", tint: .mintAccent, fill: 0.12,
                                 kind: .circle, disabledLook: s.scanning))
        .disabled(s.scanning)
    }

    var controls: some View {
        HStack(spacing: 10) {
            Button { s.skipRecent.toggle() } label: {
                HStack(spacing: 5) {
                    Image(systemName: s.skipRecent ? "checkmark.square.fill" : "square")
                        .font(.system(size: 11))
                        .foregroundStyle(s.skipRecent ? Color.mintAccent : .white.opacity(0.35))
                    Text("跳过 1 小时内活动")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.62))
                }
                .padding(.horizontal, 9).padding(.vertical, 5)
            }.buttonStyle(GlassButton(state: s, key: "skiprecent", fill: 0.07, kind: .capsule))
            Spacer()
            if !s.denied.isEmpty {
                Button { s.showDenied.toggle() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.shield.fill")
                            .font(.system(size: 10))
                        Text("\(s.denied.count) 项受限")
                            .font(.system(size: 10.5))
                    }
                    .foregroundStyle(Color.orange.opacity(0.95))
                    .padding(.horizontal, 9).padding(.vertical, 5)
                }.buttonStyle(GlassButton(state: s, key: "denied", tint: .orange, fill: 0.14, kind: .capsule))
            }
            Button { s.selectAll() } label: {
                Text(s.allSelected ? "取消全选" : "全选")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.mintAccent)
                    .padding(.horizontal, 10).padding(.vertical, 5)
            }.buttonStyle(GlassButton(state: s, key: "selectall", tint: .mintAccent, fill: 0.15, kind: .capsule))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 9)
    }

    var list: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 8) {
                if s.showDenied {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("以下路径被保护或无权限，不会处理")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                        ForEach(s.denied, id: \.self) { d in
                            Text(d).font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.38))
                                .lineLimit(1).truncationMode(.middle)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(11)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11))
                }
                ForEach(Category.allCases) { c in
                    if !s.grouped(c).isEmpty { CategoryCard(category: c) }
                }
                Text("扫描为只读操作。删除只移入废纸篓，可随时恢复。")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.28))
                    .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    var footer: some View {
        VStack(spacing: 0) {
            Divider().overlay(Color.white.opacity(0.07))
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.selected.isEmpty ? "未选择" : "已选 \(s.selected.count) 项")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white)
                    Text(s.selected.isEmpty ? "勾选后可移入废纸篓" : fmtBytes(s.selectedBytes))
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                }
                Spacer()
                if s.categoryBytes(.trash) > 0 {
                    Button { s.revealTrash() } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.5))
                            .frame(width: 36, height: 34)
                    }.buttonStyle(GlassButton(state: s, key: "opentrash", radius: 10))
                    .help("在 Finder 中打开废纸篓（本应用不清空废纸篓）")
                }
                Button {
                    s.requestExpand?()
                    s.openConfirm()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down.to.line.compact")
                            .font(.system(size: 11, weight: .semibold))
                        Text("移到废纸篓")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(s.selected.isEmpty ? Color.white.opacity(0.35) : Color.black)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                }
                .buttonStyle(GlassButton(state: s, key: "movetrash", tint: .mintAccent, fill: 0.90,
                                         kind: .capsule, disabledLook: s.selected.isEmpty))
                .disabled(s.selected.isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(Color.black.opacity(0.28))
        .overlay(alignment: .top) {
            Rectangle().fill(Color.white.opacity(0.09)).frame(height: 0.5)
        }
    }

    var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(Color.mintAccent.opacity(0.8))
            Text("先扫描，再决定")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
            Text("扫描只统计占用，不改动任何文件。\n扫完可逐项勾选，也可全选后一次移入废纸篓。")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.45))
                .multilineTextAlignment(.center)
                .lineSpacing(3)
            Button { s.scan() } label: {
                Text("开始扫描")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22).padding(.vertical, 10)
            }.buttonStyle(GlassButton(state: s, key: "startscan", tint: .mintAccent, fill: 0.90, kind: .capsule))
            .padding(.top, 4)
            Spacer()
            Button { s.quit() } label: {
                Text("退出净岛").font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.horizontal, 14).padding(.vertical, 6)
            }.buttonStyle(GlassButton(state: s, key: "quit2", fill: 0.07, kind: .capsule))
            .padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }
}

struct CategoryCard: View {
    @EnvironmentObject var s: AppState
    let category: Category

    var open: Bool { s.openCategory == category }
    var items: [ScanItem] { s.grouped(category) }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    s.openCategory = open ? nil : category
                }
            } label: {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.tint(category.tint).opacity(0.16))
                        .frame(width: 28, height: 28)
                        .overlay {
                            Image(systemName: category.symbol)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color.white.tint(category.tint))
                        }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(category.rawValue)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                        Text(category.note)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.35))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(fmtBytes(s.categoryBytes(category)))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        HStack(spacing: 3) {
                            ForEach(RiskLevel.allCases, id: \.rawValue) { lv in
                                let n = s.riskCount(category, lv)
                                if n > 0 {
                                    Text("\(lv.short)\(n)")
                                        .font(.system(size: 8.5, weight: .semibold))
                                        .foregroundStyle(Color.white.tint(lv.tintName).opacity(0.9))
                                }
                            }
                        }
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.3))
                        .rotationEffect(.degrees(open ? 90 : 0))
                }
                .padding(11)
            }.buttonStyle(.plain)

            if open {
                VStack(spacing: 0) {
                    ForEach(items.prefix(40)) { it in
                        ItemRow(item: it)
                    }
                    if items.count > 40 {
                        Text("另有 \(items.count - 40) 项较小，未列出")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.3))
                            .padding(.vertical, 6)
                    }
                    if category == .trash {
                        Text("本应用不清空废纸篓，请点右下角按钮在 Finder 中自行处理。")
                            .font(.system(size: 9.5))
                            .foregroundStyle(Color.orange.opacity(0.75))
                            .padding(.horizontal, 11).padding(.bottom, 9)
                    }
                }
                .padding(.bottom, 4)
            }
        }
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(LinearGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.04)],
                                       startPoint: .top, endPoint: .bottom), lineWidth: 0.6)
        }
    }
}

struct ItemRow: View {
    @EnvironmentObject var s: AppState
    let item: ScanItem

    var hover: Bool { s.hovered == item.url }
    var checked: Bool { s.selected.contains(item.url) }
    var locked: Bool { item.category == .trash }

    var body: some View {
        Button { if !locked { s.toggle(item.url) } } label: {
            HStack(spacing: 9) {
                if locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.25))
                        .frame(width: 16)
                } else {
                    Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14))
                        .foregroundStyle(checked ? Color.mintAccent : .white.opacity(0.22))
                        .frame(width: 16)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(locked ? 0.45 : 0.88))
                        .lineLimit(1).truncationMode(.middle)
                    Text(item.riskReason)
                        .font(.system(size: 8.5))
                        .foregroundStyle(Color.white.tint(item.risk.tintName).opacity(0.65))
                        .lineLimit(1).truncationMode(.tail)
                }
                Spacer()
                RiskBadge(level: item.risk, compact: true)
                Text(fmtBytes(item.bytes))
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(width: 68, alignment: .trailing)
            }
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(hover && !locked ? Color.white.opacity(0.05) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onHover { on in
            if on { s.hovered = item.url }
            else if s.hovered == item.url { s.hovered = nil }
        }
        .padding(.horizontal, 5)
        .contextMenu {
            Button("在 Finder 中显示") {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            }
            Button("复制路径") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.url.path, forType: .string)
            }
        }
    }
}

struct ModalBackdrop: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
        }
        .ignoresSafeArea()
    }
}

struct ConfirmSheet: View {
    @EnvironmentObject var s: AppState
    var targets: [ScanItem] { s.selectedItems.filter { $0.category != .trash } }

    var body: some View {
        ZStack {
            ModalBackdrop()
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Color.orange)
                    Text("确认移入废纸篓")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Text("以下 \(targets.count) 项共 \(fmtBytes(s.selectedBytes)) 将移入废纸篓，可在 Finder 中「放回原处」恢复。每批最多 10 项，出错立即停止。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                if !s.selectedHigh.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Image(systemName: "xmark.shield.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.white.tint("red"))
                            Text("含 \(s.selectedHigh.count) 项高风险，请再确认")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(Color.white.tint("red"))
                        }
                        ForEach(s.selectedHigh.prefix(3)) { h in
                            Text("· \(h.name)：\(h.riskReason)")
                                .font(.system(size: 9))
                                .foregroundStyle(.white.opacity(0.55))
                                .lineLimit(2)
                        }
                        if s.selectedHigh.count > 3 {
                            Text("· 另有 \(s.selectedHigh.count - 3) 项")
                                .font(.system(size: 9))
                                .foregroundStyle(.white.opacity(0.4))
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.tint("red").opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 10))
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(targets) { t in
                            HStack(spacing: 6) {
                                Text(fmtBytes(t.bytes))
                                    .font(.system(size: 9.5, design: .rounded))
                                    .foregroundStyle(Color.mintAccent.opacity(0.85))
                                    .frame(width: 60, alignment: .trailing)
                                Text(t.url.path.replacingOccurrences(of: Safety.home.path, with: "~"))
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 0)
                                RiskBadge(level: t.risk, compact: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: min(CGFloat(targets.count) * 17 + 6, 168))
                .padding(10)
                .background(Color.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))

                Text("桌面、文档、下载、照片、邮件、密钥串等目录已硬性保护，不在处理范围内。")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.38))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    Button { s.closeConfirm() } label: {
                        Text("取消")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                    }.buttonStyle(GlassButton(state: s, key: "cancel", fill: 0.11, kind: .capsule))
                    ConfirmActionButton()
                }
            }
            .padding(18)
            .frame(width: s.panelW - 40)
            .transition(.riseIn)
            .background {
                LiquidGlass(shape: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: 20, style: .continuous), tint: 0.80)
            }
        }
        .frame(width: s.panelW, height: s.panelH)
    }
}

struct WorkingSheet: View {
    @EnvironmentObject var s: AppState
    var body: some View {
        ZStack {
            ModalBackdrop()
            VStack(spacing: 13) {
                ProgressView()
                    .controlSize(.large)
                    .tint(Color.mintAccent)
                Text("正在移入废纸篓")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                Text("\(s.workDone) / \(s.workTotal)")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
                Text("每批 10 项，出错立即停止")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.32))
            }
            .padding(.vertical, 28).padding(.horizontal, 34)
            .transition(.riseIn)
            .background {
                LiquidGlass(shape: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: 20, style: .continuous), tint: 0.80)
            }
        }
        .frame(width: s.panelW, height: s.panelH)
    }
}

struct ResultSheet: View {
    @EnvironmentObject var s: AppState
    var body: some View {
        ZStack {
            ModalBackdrop()
            VStack(spacing: 13) {
                Image(systemName: s.resultOK ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(s.resultOK ? Color.mintAccent : Color.orange)
                ScrollView {
                    Text(s.resultText)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.78))
                        .lineSpacing(4)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }.frame(maxHeight: 210)
                Button { s.showResult = false } label: {
                    Text("好")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 36).padding(.vertical, 10)
                }.buttonStyle(GlassButton(state: s, key: "ok", tint: .mintAccent, fill: 0.90, kind: .capsule))
            }
            .padding(20)
            .frame(width: s.panelW - 60)
            .transition(.riseIn)
            .background {
                LiquidGlass(shape: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: 20, style: .continuous), tint: 0.80)
            }
        }
        .frame(width: s.panelW, height: s.panelH)
    }
}
struct GuideSheet: View {
    @EnvironmentObject var s: AppState
    var body: some View {
        ZStack {
            ModalBackdrop()
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 14))
                        .foregroundStyle(Color.mintAccent)
                    Text("风险指南")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Button { s.showGuide = false } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white.opacity(0.5))
                            .frame(width: 26, height: 26)
                    }.buttonStyle(GlassButton(state: s, key: "guideclose", fill: 0.10, kind: .circle))
                }
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(RiskLevel.allCases, id: \.rawValue) { lv in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Image(systemName: lv.symbol)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color.white.tint(lv.tintName))
                                    Text(lv.label)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.white)
                                    Text(lv.summary)
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.white.opacity(0.45))
                                }
                                Text(lv.detail)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.white.opacity(0.62))
                                    .lineSpacing(3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white.tint(lv.tintName).opacity(0.09),
                                        in: RoundedRectangle(cornerRadius: 11))
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text("判定会按实际情况上调")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("· 应用正在运行 → 至少中风险，建议先退出\n· 24 小时内有活动 → 低风险升为中风险\n· 1 小时内仍在写入 → 直接判为高风险\n· 未能识别用途的缓存 → 保守判为中风险")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.white.opacity(0.58))
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11))

                        VStack(alignment: .leading, spacing: 5) {
                            Text("无论风险高低，这些始终不动")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("桌面、文档、下载、影片、音乐、图片、照片库、邮件、信息、通讯录、密钥串、Application Support、iCloud 云盘、.ssh、.config，以及系统目录。\n容器目录本身不可删，只能删其子项。废纸篓只统计，不清空。")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.white.opacity(0.58))
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11))

                        Text("「全选」只勾选低风险与中风险。高风险必须你逐项手动勾选，确认时会再次单独列出提醒。所有删除只移入废纸篓，可随时恢复。")
                            .font(.system(size: 9.5))
                            .foregroundStyle(Color.mintAccent.opacity(0.75))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(18)
            .frame(width: s.panelW - 32, height: s.panelH - 70)
            .transition(.riseIn)
            .background {
                LiquidGlass(shape: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: 20, style: .continuous), tint: 0.80)
            }
        }
        .frame(width: s.panelW, height: s.panelH)
    }
}

struct RiseModifier: ViewModifier {
    var t: Double
    func body(content: Content) -> some View {
        content.scaleEffect(1 - 0.03 * t).offset(y: 8 * t)
    }
}

extension AnyTransition {
    static var riseIn: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .modifier(active: RiseModifier(t: 1),
                                                         identity: RiseModifier(t: 0))),
            removal: .opacity
        )
    }
}

struct JellyValues {
    var sx: Double = 1
    var sy: Double = 1
}

enum GlassShapeKind { case rounded, capsule, circle }

struct GlassButton: ButtonStyle {
    var state: AppState
    var key: String
    var tint: Color = .white
    var fill: Double = 0.09
    var radius: CGFloat = 8
    var kind: GlassShapeKind = .rounded
    var disabledLook: Bool = false

    func shape() -> AnyShape {
        switch kind {
        case .capsule: return AnyShape(Capsule(style: .continuous))
        case .circle: return AnyShape(Circle())
        case .rounded: return AnyShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        let hovered = state.hoveredButton == key && !disabledLook
        let pressed = configuration.isPressed
        let f = disabledLook ? 0.05 : fill * (pressed ? 0.72 : (hovered ? 1.7 : 1.0))
        let borderTop = disabledLook ? 0.08 : (hovered ? 0.50 : 0.26)
        let sh = shape()
        return configuration.label
            .background {
                ZStack {
                    sh.fill(tint.opacity(f))
                    sh.fill(LinearGradient(colors: [Color.white.opacity(hovered ? 0.14 : 0.09), Color.clear],
                                           startPoint: .top, endPoint: .center))
                }
            }
            .overlay {
                sh.stroke(LinearGradient(colors: [tint.opacity(borderTop), tint.opacity(0.06)],
                                         startPoint: .top, endPoint: .bottom), lineWidth: 0.7)
            }
            .overlay {
                if (state.ripple[key] ?? 0) > 0 {
                    WaterRipple(trigger: state.ripple[key] ?? 0, tint: tint, shape: sh)
                }
            }
            .animation(.easeOut(duration: 0.14), value: hovered)
            .keyframeAnimator(initialValue: JellyValues(), trigger: state.jelly[key] ?? 0) { view, v in
                view.scaleEffect(x: v.sx, y: v.sy, anchor: .center)
            } keyframes: { _ in
                KeyframeTrack(\.sx) {
                    CubicKeyframe(1.14, duration: 0.085)
                    SpringKeyframe(0.93, duration: 0.20, spring: .bouncy(duration: 0.34, extraBounce: 0.42))
                    SpringKeyframe(1.05, duration: 0.17, spring: .bouncy(duration: 0.30, extraBounce: 0.34))
                    SpringKeyframe(1.0, duration: 0.24, spring: .smooth(duration: 0.26))
                }
                KeyframeTrack(\.sy) {
                    CubicKeyframe(0.84, duration: 0.085)
                    SpringKeyframe(1.12, duration: 0.20, spring: .bouncy(duration: 0.34, extraBounce: 0.42))
                    SpringKeyframe(0.96, duration: 0.17, spring: .bouncy(duration: 0.30, extraBounce: 0.34))
                    SpringKeyframe(1.0, duration: 0.24, spring: .smooth(duration: 0.26))
                }
            }
            .onChange(of: pressed) { _, isDown in
                if isDown { state.poke(key) }
            }
            .onHover { on in
                if on { state.hoveredButton = key }
                else if state.hoveredButton == key { state.hoveredButton = nil }
            }
    }
}

struct RippleState {
    var s: Double = 0.03
    var a: Double = 0
    var ph: Double = 0
    var am: Double = 0.055
}

struct WaveCircle: Shape {
    var phase: Double
    var amplitude: Double
    var lobes: Double = 5

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(phase, amplitude) }
        set { phase = newValue.first; amplitude = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let base = min(rect.width, rect.height) / 2
        var p = Path()
        let steps = 48
        for i in 0...steps {
            let t = Double(i) / Double(steps) * 2 * .pi
            let r = base * (1 + amplitude * sin(lobes * t + phase))
            let pt = CGPoint(x: c.x + r * cos(t), y: c.y + r * sin(t))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

struct WaterRipple: View {
    var trigger: Int
    var tint: Color
    var shape: AnyShape

    var body: some View {
        GeometryReader { g in
            let d = max(g.size.width, g.size.height) * 1.4
            ZStack {
                Circle()
                    .fill(tint)
                    .frame(width: d, height: d)
                    .keyframeAnimator(initialValue: RippleState(), trigger: trigger) { v, k in
                        v.scaleEffect(k.s).opacity(k.a)
                    } keyframes: { _ in
                        KeyframeTrack(\.s) {
                            CubicKeyframe(0.55, duration: 0.18)
                            CubicKeyframe(1.0, duration: 0.34)
                        }
                        KeyframeTrack(\.a) {
                            LinearKeyframe(0.15, duration: 0.05)
                            CubicKeyframe(0.06, duration: 0.24)
                            CubicKeyframe(0.0, duration: 0.23)
                        }
                    }

                Color.clear
                    .frame(width: d, height: d)
                    .keyframeAnimator(initialValue: RippleState(), trigger: trigger) { _, k in
                        WaveCircle(phase: k.ph, amplitude: k.am)
                            .stroke(tint, lineWidth: 1.6)
                            .frame(width: d, height: d)
                            .scaleEffect(k.s)
                            .opacity(k.a)
                    } keyframes: { _ in
                        KeyframeTrack(\.s) {
                            CubicKeyframe(0.5, duration: 0.18)
                            CubicKeyframe(0.84, duration: 0.22)
                            CubicKeyframe(1.0, duration: 0.26)
                        }
                        KeyframeTrack(\.a) {
                            LinearKeyframe(0.62, duration: 0.05)
                            CubicKeyframe(0.34, duration: 0.26)
                            CubicKeyframe(0.0, duration: 0.35)
                        }
                        KeyframeTrack(\.ph) {
                            LinearKeyframe(0.0, duration: 0.05)
                            CubicKeyframe(2.2, duration: 0.30)
                            CubicKeyframe(4.4, duration: 0.31)
                        }
                        KeyframeTrack(\.am) {
                            LinearKeyframe(0.075, duration: 0.10)
                            CubicKeyframe(0.040, duration: 0.28)
                            CubicKeyframe(0.012, duration: 0.28)
                        }
                    }
            }
            .frame(width: g.size.width, height: g.size.height)
            .clipShape(shape)
        }
        .allowsHitTesting(false)
    }
}

struct ConfirmActionButton: View {
    @EnvironmentObject var s: AppState

    var label: String {
        if !s.confirmArmed { return "稍候…" }
        if s.needsHold { return s.holdActive ? "继续按住…" : "长按确认移入" }
        return "确认移入"
    }

    var body: some View {
        let armed = s.confirmArmed
        let tint = Color.mintAccent
        let base: Double = armed ? 0.90 : 0.22
        GeometryReader { g in
            ZStack {
                Capsule(style: .continuous).fill(tint.opacity(base))
                Capsule(style: .continuous)
                    .fill(LinearGradient(colors: [Color.white.opacity(armed ? 0.12 : 0.05), Color.clear],
                                         startPoint: .top, endPoint: .center))
                if s.needsHold && s.holdProgress > 0 {
                    HStack(spacing: 0) {
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.30))
                            .frame(width: g.size.width * s.holdProgress)
                        Spacer(minLength: 0)
                    }
                }
                HStack(spacing: 5) {
                    if s.needsHold && armed {
                        Image(systemName: s.holdActive ? "hand.point.up.left.fill" : "hand.point.up.left")
                            .font(.system(size: 10, weight: .semibold))
                    } else if !armed {
                        Image(systemName: "hourglass")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    Text(label)
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(armed ? Color.black : Color.white.opacity(0.5))
            }
            .overlay {
                Capsule(style: .continuous)
                    .stroke(LinearGradient(colors: [tint.opacity(armed ? 0.45 : 0.14), tint.opacity(0.06)],
                                           startPoint: .top, endPoint: .bottom), lineWidth: 0.7)
            }
            .scaleEffect(s.holdActive ? 0.975 : 1.0)
            .animation(.easeOut(duration: 0.12), value: s.holdActive)
            .animation(.easeOut(duration: 0.20), value: armed)
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard armed else { return }
                        if s.needsHold { s.beginHold() }
                    }
                    .onEnded { _ in
                        guard armed else { return }
                        if s.needsHold {
                            s.cancelHold()
                        } else {
                            s.performTrash()
                        }
                    }
            )
        }
        .frame(height: 36)
        .frame(maxWidth: .infinity)
    }
}
