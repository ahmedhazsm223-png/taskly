import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Open as a tall, phone-like window in the middle of the screen.
    self.setContentSize(NSSize(width: 460, height: 860))
    self.minSize = NSSize(width: 380, height: 620)
    self.title = "Taskly"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
