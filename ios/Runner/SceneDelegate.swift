import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  /// Also called for Face ID, permission questions and the control center.
  override func sceneWillResignActive(_ scene: UIScene) {
    AppShell.showCover(in: scene)
    super.sceneWillResignActive(scene)
  }

  /// The system takes the app switcher picture right after this returns.
  override func sceneDidEnterBackground(_ scene: UIScene) {
    // Before Flutter hears of it, so that Dart always finds the time.
    AppShell.enteredBackground()
    AppShell.showCover(in: scene)
    // The keyboard is not covered and can suggest words of a note.
    window?.endEditing(true)
    super.sceneDidEnterBackground(scene)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    AppShell.uncoverWhenReady()
  }
}
