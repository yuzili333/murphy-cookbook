import MurphyCore
import SwiftUI

struct SettingsView: View {
  @Environment(\.dismiss) private var dismiss
  let model: AppModel

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Picker(
            model.text("语言", "Language"),
            selection: Binding(
              get: { model.locale },
              set: { locale in model.setLocale(locale) }
            )
          ) {
            Text("中文").tag(AppLocale.zh)
            Text("English").tag(AppLocale.en)
          }
          .pickerStyle(.inline)
          .accessibilityIdentifier("language-picker")
        } header: {
          Text(model.text("语言", "Language"))
        } footer: {
          Text(
            model.text(
              "语言变更会立即应用于界面和后续生成内容。",
              "Language changes apply immediately to the interface and future responses."
            )
          )
        }

        Section {
          Toggle(
            model.text("显示拼音", "Show Pinyin"),
            isOn: Binding(
              get: { model.pronunciationEnabled },
              set: { isEnabled in model.setPronunciationEnabled(isEnabled) }
            )
          )
          .accessibilityIdentifier("pronunciation-toggle")
        } header: {
          Text(model.text("阅读辅助", "Reading Support"))
        } footer: {
          Text(
            model.text(
              "开启后，后续生成的菜名和识字内容会包含拼音。",
              "When enabled, future recipe names and reading activities include Pinyin."
            )
          )
        }
      }
      .formStyle(.grouped)
      .scrollContentBackground(.hidden)
      .background(MurphyTheme.background)
      .navigationTitle(model.text("设置", "Settings"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button(model.text("完成", "Done")) { dismiss() }
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("close-settings")
        }
      }
    }
    .accessibilityIdentifier("settings-sheet")
    .tint(MurphyTheme.primary)
  }
}
