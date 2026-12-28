import Foundation
import CoreGraphics

struct HoverIntent {
    var dwell: Double = 0.22
    var stillRadius: Double = 14
    var maxSpeed: Double = 900
    var cooldown: Double = 0.70

    private var enterTime: Double?
    private var anchor: CGPoint?
    private var last: CGPoint?
    private var lastT: Double?
    private var cooldownUntil: Double = 0

    var inCooldownUntil: Double { cooldownUntil }

    mutating func reset() {
        enterTime = nil
        anchor = nil
    }

    mutating func clearTracking() {
        reset()
        last = nil
        lastT = nil
    }

    mutating func noteCollapsed(at t: Double) {
        clearTracking()
        cooldownUntil = t + cooldown
    }

    func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
        hypot(Double(a.x - b.x), Double(a.y - b.y))
    }

    mutating func feed(inside: Bool, p: CGPoint, t: Double) -> Bool {
        defer { last = p; lastT = t }

        if t < cooldownUntil { reset(); return false }
        guard inside else { reset(); return false }

        if let lp = last, let lt = lastT, t > lt {
            let speed = distance(p, lp) / (t - lt)
            if speed > maxSpeed {
                enterTime = t
                anchor = p
                return false
            }
        }

        if enterTime == nil || anchor == nil {
            enterTime = t
            anchor = p
            return false
        }

        if distance(p, anchor!) > stillRadius {
            enterTime = t
            anchor = p
            return false
        }

        return t - enterTime! >= dwell
    }
}

struct HoldGate {
    var required: Double = 0.90
    private var started: Double?

    var isActive: Bool { started != nil }

    mutating func begin(_ t: Double) {
        if started == nil { started = t }
    }

    mutating func cancel() { started = nil }

    func progress(_ t: Double) -> Double {
        guard let s = started, required > 0 else { return 0 }
        return min(1.0, max(0.0, (t - s) / required))
    }

    func isComplete(_ t: Double) -> Bool {
        guard let s = started else { return false }
        return t - s >= required
    }
}

enum GuardSettings {
    private static let key = "NotchSweep.guardEnabled"

    static var enabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: key) == nil { return true }
            return UserDefaults.standard.bool(forKey: key)
        }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}