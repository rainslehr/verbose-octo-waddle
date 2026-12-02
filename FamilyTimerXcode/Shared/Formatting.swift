import Foundation

/// 9:05, 1:02:03, or with hundredths 0:42.17
func formatClock(_ seconds: TimeInterval, hundredths: Bool = false) -> String {
    let value = hundredths ? max(0, seconds) : max(0, seconds).rounded(.up)
    let whole = Int(value)
    let h = whole / 3600, m = whole / 60 % 60, s = whole % 60
    var out = h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    if hundredths {
        out += String(format: ".%02d", Int(value * 100) % 100)
    }
    return out
}
