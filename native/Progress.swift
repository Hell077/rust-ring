import Cocoa

// One panel per operation. Delay its appearance to avoid flashing for quick jobs.
final class OperationProgress {
  private let panel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 304, height: 86),
    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
  private let title = NSTextField(labelWithString: "")
  private let timing = NSTextField(labelWithString: "")
  private let detail = NSTextField(labelWithString: "")
  private let bar = NSProgressIndicator()
  private let start = ProcessInfo.processInfo.systemUptime
  private var timer: Timer?
  private var fraction = 0.0
  private var measured = false
  private var closed = false
  init(_ action: String) {
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.ignoresMouseEvents = true
    let view = NSView(frame: panel.contentView!.bounds)
    view.wantsLayer = true
    view.layer?.cornerRadius = 16
    view.layer?.backgroundColor = NSColor(white: 0.09, alpha: 0.96).cgColor
    panel.contentView = view
    panel.appearance = NSAppearance(named: .darkAqua)
    for field in [title, timing, detail] {
      field.lineBreakMode = .byTruncatingMiddle
      field.maximumNumberOfLines = 1
      field.textColor = .white
      view.addSubview(field)
    }
    title.frame = NSRect(x: 14, y: 52, width: 152, height: 20)
    title.font = .systemFont(ofSize: 13, weight: .semibold)
    title.stringValue = tr(action)
    timing.frame = NSRect(x: 166, y: 53, width: 124, height: 18)
    timing.alignment = .right
    timing.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    timing.textColor = NSColor(red: 0.72, green: 0.97, blue: 0.53, alpha: 1)
    detail.frame = NSRect(x: 14, y: 11, width: 276, height: 17)
    detail.font = .systemFont(ofSize: 11)
    detail.textColor = .lightGray
    bar.frame = NSRect(x: 16, y: 32, width: 272, height: 14)
    bar.style = .bar
    bar.maxValue = 1
    bar.isIndeterminate = true
    view.addSubview(bar)
    bar.startAnimation(nil)
    let screen =
      (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main!)
      .visibleFrame
    panel.setFrameOrigin(NSPoint(x: screen.maxX - 322, y: screen.minY + 18))
    timer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { [weak self] _ in
      self?.refresh()
    }
  }
  func update(_ name: String, _ index: Int, _ total: Int, _ part: Double) {
    DispatchQueue.main.async {
      guard !self.closed else { return }
      self.detail.stringValue =
        (total > 1 ? "\(index+1) " + tr("из") + " \(total)  ·  " : "") + name
      self.fraction = max(self.fraction, (Double(index) + min(1, max(0, part))) / Double(total))
      if !self.measured && (total > 1 || part > 0) {
        self.measured = true
        self.bar.stopAnimation(nil)
        self.bar.isIndeterminate = false
      }
      self.bar.doubleValue = min(0.99, self.fraction)
    }
  }
  private func refresh() {
    let elapsed = ProcessInfo.processInfo.systemUptime - start
    func clock(_ seconds: Double) -> String {
      let n = Int(min(359999, seconds.rounded(.up)))
      return n >= 3600
        ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60)
        : String(format: "%d:%02d", n / 60, n % 60)
    }
    if fraction >= 1 {
      timing.stringValue = tr("Завершение…")
    } else if measured {
      let remaining = elapsed * (1 - fraction) / max(fraction, 0.000001)
      let eta = elapsed >= 1 && fraction > 0 && remaining < 359999 ? " · ≈ " + clock(remaining) : ""
      timing.stringValue = "\(Int(fraction*100))%" + eta
    } else {
      timing.stringValue =
        (RingLanguage.code == "es" ? "Tiempo" : tr("Прошло")) + " " + clock(elapsed)
    }
    if !panel.isVisible { panel.orderFrontRegardless() }
  }
  func close() {
    closed = true
    timer?.invalidate()
    bar.stopAnimation(nil)
    panel.orderOut(nil)
  }
}
