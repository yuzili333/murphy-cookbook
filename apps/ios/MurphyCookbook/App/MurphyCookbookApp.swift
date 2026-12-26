import MurphyCore
import MurphyIntents
import SwiftData
import SwiftUI
import UIKit

extension Notification.Name {
  static let focusMurphyComposer = Notification.Name("focusMurphyComposer")
}

@main
@MainActor
struct MurphyCookbookApp: App {
  @UIApplicationDelegateAdaptor(MurphyAppDelegate.self) private var appDelegate
  @Environment(\.scenePhase) private var scenePhase
  @AppStorage("murphy.locale") private var storedLocale = AppLocale.zh.rawValue
  @AppStorage("murphy.pronunciation") private var storedPronunciation = true
  @AppStorage("murphy.active-session") private var storedSessionID = ""
  @State private var model: AppModel
  private let persistence: PersistenceController

  init() {
    let persistence = try! PersistenceController(
      inMemory: ProcessInfo.processInfo.arguments.contains("-phone-ui-tests"))
    self.persistence = persistence
    let model = AppModel(api: .configured(), persistence: persistence)
    if UIDevice.current.userInterfaceIdiom == .phone {
      if UserDefaults.standard.string(forKey: "murphy.locale") == nil {
        model.locale = Locale.preferredLanguages.first?.hasPrefix("zh") == true ? .zh : .en
      }
      #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-phone-ui-tests") { model.setLocale(.en) }
      #endif
      model.pronunciationEnabled = false
    }
    _model = State(initialValue: model)
    _ = MurphyShortcuts.self
  }

  var body: some Scene {
    WindowGroup {
      RootGateView(model: model)
        .modelContainer(persistence.container)
        .environment(\.locale, Locale(identifier: model.locale.identifier))
        .task {
          await model.bootstrap(
            includeSeasonalSuggestions: UIDevice.current.userInterfaceIdiom != .phone)
        }
        .onChange(of: model.locale) { _, value in
          storedLocale = value.rawValue
        }
        .onChange(of: model.pronunciationEnabled) { _, value in storedPronunciation = value }
        .onChange(of: model.activeSessionID) { _, value in storedSessionID = value }
        .onChange(of: storedLocale) { _, value in
          guard let locale = AppLocale(rawValue: value), locale != model.locale else { return }
          model.setLocale(locale)
        }
        .onChange(of: storedPronunciation) { _, value in
          guard value != model.pronunciationEnabled else { return }
          model.setPronunciationEnabled(value)
        }
        .onChange(of: storedSessionID) { _, value in
          guard value != model.activeSessionID else { return }
          model.selectConversation(id: value)
        }
        .onChange(of: scenePhase) { _, phase in
          if phase == .active { Task { await model.consumeIntentRoutes() } }
        }
    }
    .commands {
      CommandGroup(replacing: .newItem) {
        Button(model.text("新建对话", "New Conversation")) { model.createConversation() }
          .keyboardShortcut("n", modifiers: .command)
      }
      CommandMenu("Murphy") {
        Button(model.text("聚焦食材输入", "Focus Ingredient Input")) {
          NotificationCenter.default.post(name: .focusMurphyComposer, object: nil)
        }
        .keyboardShortcut("k", modifiers: .command)
      }
      CommandGroup(replacing: .appSettings) {
        Button(model.text("设置", "Settings")) { model.presentedSheet = .settings }
          .keyboardShortcut(",", modifiers: .command)
      }
    }
  }

}

@MainActor
private final class MurphyAppDelegate: NSObject, UIApplicationDelegate {
  func application(
    _ application: UIApplication,
    supportedInterfaceOrientationsFor window: UIWindow?
  ) -> UIInterfaceOrientationMask {
    UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
  }
}
