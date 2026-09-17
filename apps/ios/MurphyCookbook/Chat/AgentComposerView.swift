import MurphyCore
import PhotosUI
import SwiftUI
import SwiftUIX
import UniformTypeIdentifiers

struct AgentComposerView: View {
  @Bindable var model: AppModel
  @Binding var photoSelection: PhotosPickerItem?
  let speechRecognizer: SpeechRecognizerService
  let layoutMode: MurphyLayoutMode

  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @FocusState private var isFocused: Bool
  @State private var isPhotoPickerPresented = false

  var body: some View {
    VStack(spacing: 10) {
      SeasonalQuickInputs(model: model)
      composerSurface
    }
    .frame(maxWidth: layoutMode.contentMaxWidth)
    .padding(.horizontal, layoutMode.horizontalPadding)
    .padding(.top, 8)
    .padding(.bottom, 14)
    .frame(maxWidth: .infinity)
    .background(.clear)
    .onDrop(of: [UTType.image.identifier], isTargeted: nil, perform: handleDrop)
    .onReceive(NotificationCenter.default.publisher(for: .focusMurphyComposer)) { _ in
      isFocused = true
    }
    .photosPicker(
      isPresented: $isPhotoPickerPresented,
      selection: $photoSelection,
      matching: .images
    )
  }

  @ViewBuilder
  private var composerSurface: some View {
    if reduceTransparency {
      composerContent
        .background(
          MurphyTheme.raisedSurface,
          in: RoundedRectangle(cornerRadius: 32, style: .continuous)
        )
        .overlay {
          RoundedRectangle(cornerRadius: 32, style: .continuous)
            .stroke(MurphyTheme.pageEdge.opacity(0.82), lineWidth: 1)
        }
    } else if #available(iOS 26.0, *) {
      composerContent
        .glassEffect(
          .regular.tint(MurphyTheme.primary.opacity(0.045)),
          in: .rect(cornerRadius: 32)
        )
    } else {
      composerContent
        .background {
          VisualEffectBlurView(blurStyle: .systemThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        }
        .overlay {
          RoundedRectangle(cornerRadius: 32, style: .continuous)
            .stroke(MurphyTheme.pageEdge.opacity(0.72), lineWidth: 1)
        }
        .shadow(color: MurphyTheme.shadow.opacity(0.09), radius: 18, y: 8)
    }
  }

  private var composerContent: some View {
    let takePhotoTitle = model.text("拍摄食材", "Take Photo")
    let choosePhotoTitle = model.text("从照片选择", "Choose Photo")
    return HStack(alignment: .bottom, spacing: 10) {
      Menu {
        Button(action: openCamera) {
          Label(takePhotoTitle, systemImage: "camera")
        }
        Button {
          isPhotoPickerPresented = true
        } label: {
          Label(choosePhotoTitle, systemImage: "photo.on.rectangle")
        }
        .accessibilityIdentifier("choose-ingredient-photo")
      } label: {
        Image(systemName: "plus")
          .font(.title3.weight(.semibold))
          .frame(width: 44, height: 44)
          .foregroundStyle(MurphyTheme.primary)
          .background(MurphyTheme.softSurface, in: Circle())
      }
      .accessibilityLabel(model.text("添加食材照片", "Add ingredient photo"))
      .accessibilityIdentifier("add-attachment")
      .disabled(model.isWorking)

      TextField(
        model.text("输入食材或继续提问", "Enter ingredients or ask a question"),
        text: $model.inputText,
        axis: .vertical
      )
      .font(.body)
      .lineLimit(1...4)
      .focused($isFocused)
      .submitLabel(.send)
      .onSubmit(send)
      .padding(.horizontal, 15)
      .padding(.vertical, 11)
      .background(MurphyTheme.fieldFill.opacity(0.9), in: Capsule())
      .overlay {
        Capsule().stroke(MurphyTheme.pageEdge.opacity(0.62), lineWidth: 1)
      }
      .accessibilityIdentifier("ingredient-input")

      Button(action: toggleSpeech) {
        Image(systemName: speechRecognizer.isListening ? "waveform" : "mic.fill")
          .font(.title3.weight(.semibold))
          .frame(width: 44, height: 44)
          .background(MurphyTheme.softSurface, in: Circle())
          .foregroundStyle(speechRecognizer.isListening ? MurphyTheme.primary : .secondary)
      }
      .accessibilityLabel(model.text("语音输入", "Voice input"))

      Button(action: primaryAction) {
        Image(systemName: model.isWorking ? "stop.fill" : "arrow.up")
          .font(.title3.bold())
          .frame(width: 48, height: 48)
          .foregroundStyle(.white)
          .background(MurphyTheme.primary, in: Circle())
          .shadow(color: MurphyTheme.primary.opacity(0.22), radius: 8, y: 4)
      }
      .disabled(!model.isWorking && trimmedText.isEmpty)
      .accessibilityLabel(
        model.isWorking
          ? model.text("停止生成", "Stop generating")
          : model.text("发送", "Send")
      )
      .accessibilityIdentifier(model.isWorking ? "stop-generation" : "send-ingredients")
    }
    .padding(8)
  }

  private var trimmedText: String {
    model.inputText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func openCamera() {
    model.presentedSheet = .camera
  }

  private func toggleSpeech() {
    speechRecognizer.toggle(
      locale: Locale(identifier: model.isEnglish ? "en-US" : "zh-CN")
    ) { transcript in
      model.inputText = transcript
    }
  }

  private func primaryAction() {
    model.isWorking ? model.cancelCurrentWork() : send()
  }

  private func send() {
    guard !trimmedText.isEmpty, !model.isWorking else { return }
    model.submitText()
  }

  private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
    guard let provider = providers.first else { return false }
    _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
      guard let data else { return }
      Task { @MainActor in await model.recognizeImage(data: data) }
    }
    return true
  }
}

private struct SeasonalQuickInputs: View {
  let model: AppModel

  var body: some View {
    if !model.seasonalSuggestions.isEmpty {
      VStack(alignment: .leading, spacing: 8) {
        Label(model.text("时令食材", "Seasonal Ingredients"), systemImage: "leaf.fill")
          .font(.caption.weight(.semibold))
          .foregroundStyle(MurphyTheme.herb)
          .accessibilityIdentifier("seasonal-suggestions-title")

        ScrollView(.horizontal) {
          HStack(spacing: 8) {
            ForEach(model.seasonalSuggestions) { suggestion in
              let tone = SeasonalIngredientPalette.tone(for: suggestion.name)
              Button {
                model.selectSeasonalSuggestion(suggestion)
              } label: {
                IngredientEmojiName(name: suggestion.name)
                  .lineLimit(1)
                  .font(.subheadline.weight(.semibold))
                  .foregroundStyle(tone.color)
                  .padding(.horizontal, 14)
                  .frame(minHeight: 44)
                  .background(MurphyTheme.surface, in: Capsule())
                  .overlay {
                    Capsule().stroke(tone.color.opacity(0.34), lineWidth: 1)
                  }
                  .shadow(color: tone.color.opacity(0.08), radius: 5, y: 2)
              }
              .buttonStyle(.plain)
              .help(suggestion.reason)
              .accessibilityLabel(
                model.text(
                  "时令食材：\(suggestion.name)，\(suggestion.reason)",
                  "Seasonal ingredient: \(suggestion.name), \(suggestion.reason)"
                ))
              .accessibilityIdentifier("seasonal-ingredient-\(suggestion.name)")
            }
          }
          .padding(.horizontal, 1)
        }
        .scrollIndicators(.hidden)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .disabled(model.isWorking)
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("seasonal-suggestions")
    }
  }
}
