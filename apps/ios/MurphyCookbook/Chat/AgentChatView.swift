import ExyteChat
import MurphyCore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct AgentChatView: View {
  let model: AppModel
  let layoutMode: MurphyLayoutMode

  @State private var markdownStore = AgentMarkdownStore()
  @State private var photoSelection: PhotosPickerItem?
  @State private var speechRecognizer = SpeechRecognizerService()
  @State private var speechPlayback = SpeechPlaybackService()
  @State private var scrollTarget: ScrollToParams?

  private var domainMessages: [ChatMessage] {
    model.activeSession?.messages ?? []
  }

  private var exyteMessages: [ExyteChat.Message] {
    ExyteMessageAdapter.messages(from: domainMessages)
  }

  private var latestIngredientMessageID: String? {
    domainMessages.last(where: { !$0.ingredients.isEmpty && $0.recipes.isEmpty })?.id
  }

  var body: some View {
    ExyteChat.ChatView(messages: exyteMessages, chatType: .conversation) { draft in
      send(draft)
    } messageBuilder: { parameters in
      if let message = domainMessages.first(where: { $0.id == parameters.message.id }) {
        AgentMessageView(
          model: model,
          message: message,
          markdownStore: markdownStore,
          speech: speechPlayback,
          showsIngredientControls: message.id == latestIngredientMessageID,
          layoutMode: layoutMode
        )
      }
    } inputViewBuilder: { _ in
      AgentComposerView(
        model: model,
        photoSelection: $photoSelection,
        speechRecognizer: speechRecognizer,
        layoutMode: layoutMode
      )
    }
    .setAvailableInputs([.text])
    .showDateHeaders(false)
    .showMessageMenuOnLongPress(false)
    .showNetworkConnectionProblem(false)
    .showScrollToBottomButton(true)
    .keyboardDismissMode(.interactive)
    .contentInsets(top: 22, bottom: 18, left: 0, right: 0)
    .scrollTo(scrollTarget)
    .background(AgentBackground())
    .tint(MurphyTheme.primary)
    .background {
      StreamingMarkdownBridge(model: model, markdownStore: markdownStore)
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("chat-column")
    .accessibilityValue(
      layoutMode == .landscape ? "landscape-adapted" : "compact-adapted"
    )
    .id(model.activeSessionID)
    .onChange(of: domainMessages.count, initial: true) { _, _ in
      markdownStore.retain(messageIDs: Set(domainMessages.map(\.id)))
    }
    .onChange(of: model.selectedRecipeID) { _, recipeID in
      guard let recipeID,
        let message = domainMessages.last(where: { message in
          message.recipes.contains(where: { $0.id == recipeID })
        })
      else { return }
      scrollTarget = ScrollToParams(messageID: message.id, position: .middle)
    }
    .onChange(of: photoSelection) { _, item in
      loadPhoto(item)
    }
    .onChange(of: speechRecognizer.errorMessage) { _, value in
      if let value { model.errorMessage = value }
    }
    .onDrop(of: [UTType.image.identifier], isTargeted: nil, perform: handleDrop)
  }

  private func send(_ draft: DraftMessage) {
    model.inputText = draft.text
    model.submitText()
  }

  private func loadPhoto(_ item: PhotosPickerItem?) {
    guard let item else { return }
    Task {
      defer { photoSelection = nil }
      if let data = try? await item.loadTransferable(type: Data.self) {
        await model.recognizeImage(data: data)
      }
    }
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

private struct StreamingMarkdownBridge: View {
  let model: AppModel
  let markdownStore: AgentMarkdownStore

  var body: some View {
    Color.clear
      .frame(width: 0, height: 0)
      .onChange(of: model.streamingText, initial: true) { _, text in
        markdownStore.update(messageID: model.streamingMessageID, text: text)
      }
      .onChange(of: model.streamingGeneration) { _, _ in
        markdownStore.update(messageID: model.streamingMessageID, text: model.streamingText)
      }
      .accessibilityHidden(true)
  }
}

private struct AgentBackground: View {
  var body: some View {
    MurphyTheme.background
      .ignoresSafeArea()
      .overlay(alignment: .topLeading) {
        StorybookCornerOrnament(symbol: "leaf.fill")
          .rotationEffect(.degrees(-28))
          .offset(x: -20, y: 24)
      }
      .overlay(alignment: .bottomTrailing) {
        StorybookCornerOrnament(symbol: "fork.knife")
          .rotationEffect(.degrees(18))
          .offset(x: 20, y: -112)
      }
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }
}

private struct StorybookCornerOrnament: View {
  let symbol: String

  var body: some View {
    Image(systemName: symbol)
      .font(.system(size: 76, weight: .ultraLight))
      .symbolRenderingMode(.monochrome)
      .foregroundStyle(MurphyTheme.herb.opacity(0.07))
      .frame(width: 120, height: 120)
  }
}
