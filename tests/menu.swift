// AppKit integration test. Use a disposable fixture instead of clicking in another app.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = App()
delegate.applicationDidFinishLaunching(
  Notification(name: NSApplication.didFinishLaunchingNotification))
let screen = NSScreen.main!.visibleFrame
let left = NSPoint(x: screen.minX + 100, y: screen.midY)
let right = NSPoint(x: screen.maxX - 100, y: screen.midY)
let fixture = NSPanel(
  contentRect: NSRect(x: left.x - 50, y: left.y - 20, width: 100, height: 40),
  styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
fixture.level = .floating
fixture.hidesOnDeactivate = false
fixture.contentView = NSButton(title: "Test", target: nil, action: nil)
fixture.orderFrontRegardless()
func settle() { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.08)) }
func top(_ point: NSPoint) -> Int {
  NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0)
}
func click(_ type: NSEvent.EventType, _ window: NSWindow, _ point: NSPoint) {
  let event = NSEvent.mouseEvent(
    with: type, location: window.convertPoint(fromScreen: point), modifierFlags: [],
    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
    context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
  window.sendEvent(event)
}
delegate.show([])
let point = delegate.panel.frame.contains(left) ? right : left
fixture.setFrameOrigin(NSPoint(x: point.x - 50, y: point.y - 20))
settle()
let shield = delegate.shields.first { $0.frame.contains(point) }!
precondition(delegate.shields.count == NSScreen.screens.count)
precondition(top(point) == shield.windowNumber, "Background window was reachable")
let center = delegate.panel.convertPoint(toScreen: delegate.wheel.center)
precondition(top(center) == delegate.panel.windowNumber, "Wheel not on top")
click(.leftMouseDown, shield, point)
precondition(shield.isVisible && delegate.panel.isVisible)
click(.leftMouseUp, shield, point)
settle()
precondition(delegate.shields.isEmpty && !delegate.panel.isVisible)
precondition(top(point) == fixture.windowNumber, "Shield remained after dismissal")
delegate.show([])
settle()
click(.leftMouseDown, delegate.panel, center)
precondition(delegate.panel.isVisible)
click(.leftMouseUp, delegate.panel, center)
precondition(delegate.shields.isEmpty && !delegate.panel.isVisible)
delegate.show([])
delegate.screenChanged(Notification(name: NSApplication.didChangeScreenParametersNotification))
precondition(delegate.shields.isEmpty && !delegate.panel.isVisible)
delegate.show([])
settle()
let secondary = delegate.shields.first { $0.frame.contains(point) }!
click(.rightMouseDown, secondary, point)
precondition(secondary.isVisible)
click(.rightMouseUp, secondary, point)
precondition(delegate.shields.isEmpty)
delegate.show([])
settle()
var selection: Int?
delegate.wheel.callback = { n in
  selection = n
  delegate.dismissMenu()
}
let sector = delegate.panel.convertPoint(toScreen: delegate.wheel.point(.pi / 2, 124))
click(.leftMouseDown, delegate.panel, sector)
precondition(selection == nil)
click(.leftMouseUp, delegate.panel, sector)
precondition(selection == 0 && delegate.shields.isEmpty)
print(
  "OK: sector selection, right click, overlay order, outside click, center click, display change, cleanup"
)
