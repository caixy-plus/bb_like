import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let targetSize = NSSize(width: 1360, height: 860)
    var windowFrame = self.frame
    if let screenFrame = NSScreen.main?.visibleFrame {
      let width = min(targetSize.width, screenFrame.width * 0.92)
      let height = min(targetSize.height, screenFrame.height * 0.92)
      let originX = screenFrame.origin.x + (screenFrame.width - width) / 2.0
      let originY = screenFrame.origin.y + (screenFrame.height - height) / 2.0
      windowFrame = NSRect(x: originX, y: originY, width: width, height: height)
    } else {
      windowFrame.size = targetSize
    }

    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 800, height: 600)
    self.title = "BiliPure · 轻享 B站"

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
