import MurphyCore
import PhotosUI
import SwiftUI
import UIKit

struct AgentChatView: View {
  let model: AppModel
  let layoutMode: MurphyLayoutMode

  @State private var markdownStore = AgentMarkdownStore()
  @State private var photoSelection: PhotosPickerItem?
  @State private var speechRecognizer = SpeechRecognizerService()
  @State private var speechPlayback = SpeechPlaybackService()

  private var domainMessages: [ChatMessage] {
    model.activeSession?.messages ?? []
  }

  private var latestIngredientMessageID: String? {
    domainMessages.last(where: { !$0.ingredients.isEmpty && $0.recipes.isEmpty })?.id
  }

  var body: some View {
    VStack(spacing: 0) {
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(spacing: 0) {
            ForEach(domainMessages) { message in
              AgentMessageView(
                model: model,
                message: message,
                markdownStore: markdownStore,
                speech: speechPlayback,
                showsIngredientControls: message.id == latestIngredientMessageID,
                layoutMode: layoutMode
              )
              .id(message.id)
            }
          }
          .padding(.top, 22)
          .padding(.bottom, 18)
          .background(IndirectScrollInputBridge())
        }
        .defaultScrollAnchor(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .id(model.activeSessionID)
        .onChange(of: model.selectedRecipeID) { _, recipeID in
          guard let recipeID,
            let message = domainMessages.last(where: { message in
              message.recipes.contains(where: { $0.id == recipeID })
            })
          else { return }
          withAnimation(.easeInOut(duration: 0.25)) {
            proxy.scrollTo(message.id, anchor: .center)
          }
        }
      }

      AgentComposerView(
        model: model,
        photoSelection: $photoSelection,
        speechRecognizer: speechRecognizer,
        layoutMode: layoutMode
      )
    }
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
    .onChange(of: photoSelection) { _, item in
      loadPhoto(item)
    }
    .onChange(of: speechRecognizer.errorMessage) { _, value in
      if let value { model.errorMessage = value }
    }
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

}

private struct IndirectScrollInputBridge: UIViewRepresentable {
  func makeUIView(context: Context) -> ProbeView {
    let view = ProbeView()
    DispatchQueue.main.async { [weak view] in
      view?.installIndirectScrollRecognizer()
    }
    return view
  }

  func updateUIView(_ uiView: ProbeView, context: Context) {
    uiView.installIndirectScrollRecognizer()
  }

  final class ProbeView: UIView, UIGestureRecognizerDelegate {
    private weak var scrollView: UIScrollView?
    private var previousTranslationY = CGFloat.zero
    private var pendingDeltaY = CGFloat.zero
    private var fallbackStartOffsetY: CGFloat?
    private var isFallbackScheduled = false

    private lazy var indirectScrollRecognizer: UIPanGestureRecognizer = {
      let recognizer = UIPanGestureRecognizer(
        target: self,
        action: #selector(handleIndirectScroll(_:))
      )
      recognizer.allowedScrollTypesMask = .all
      recognizer.cancelsTouchesInView = false
      recognizer.delegate = self
      recognizer.name = "Murphy conversation indirect scroll"
      return recognizer
    }()

    override func didMoveToWindow() {
      super.didMoveToWindow()
      installIndirectScrollRecognizer()
    }

    override func didMoveToSuperview() {
      super.didMoveToSuperview()
      installIndirectScrollRecognizer()
    }

    func installIndirectScrollRecognizer() {
      var ancestor = superview
      while let view = ancestor {
        if let candidate = view as? UIScrollView {
          guard scrollView !== candidate else { return }

          scrollView?.removeGestureRecognizer(indirectScrollRecognizer)
          scrollView = candidate

          // UIKit normally handles these events itself. SwiftUI's hosting scroll
          // view can lose them when interactive message content participates in
          // gesture arbitration, so route indirect input through one dedicated
          // recognizer and leave touch dragging on the native pan recognizer.
          candidate.addGestureRecognizer(indirectScrollRecognizer)
          candidate.panGestureRecognizer.allowedScrollTypesMask = .all
          return
        }
        ancestor = view.superview
      }
    }

    @objc private func handleIndirectScroll(_ recognizer: UIPanGestureRecognizer) {
      guard let scrollView else { return }

      switch recognizer.state {
      case .began:
        previousTranslationY = recognizer.translation(in: scrollView).y
        scrollView.flashScrollIndicators()
      case .changed:
        let translationY = recognizer.translation(in: scrollView).y
        let deltaY = translationY - previousTranslationY
        previousTranslationY = translationY
        pendingDeltaY += deltaY
        fallbackStartOffsetY = fallbackStartOffsetY ?? scrollView.contentOffset.y

        guard !isFallbackScheduled else { return }
        isFallbackScheduled = true

        // Give the hosting scroll view the current event first. Apply the delta
        // ourselves only when its native recognizer left the offset unchanged.
        DispatchQueue.main.async { [weak self, weak scrollView] in
          guard let self else { return }
          defer {
            pendingDeltaY = 0
            fallbackStartOffsetY = nil
            isFallbackScheduled = false
          }
          guard let scrollView, let fallbackStartOffsetY,
            abs(scrollView.contentOffset.y - fallbackStartOffsetY) < 0.5
          else { return }

          let minimumY = -scrollView.adjustedContentInset.top
          let maximumY = max(
            minimumY,
            scrollView.contentSize.height
              - scrollView.bounds.height
              + scrollView.adjustedContentInset.bottom
          )
          let targetY = min(
            maximumY,
            max(minimumY, scrollView.contentOffset.y - pendingDeltaY)
          )
          scrollView.setContentOffset(
            CGPoint(x: scrollView.contentOffset.x, y: targetY),
            animated: false
          )
        }
      case .ended, .cancelled, .failed:
        previousTranslationY = 0
      default:
        break
      }
    }

    func gestureRecognizer(
      _ gestureRecognizer: UIGestureRecognizer,
      shouldReceive event: UIEvent
    ) -> Bool {
      event.type == .scroll
    }

    func gestureRecognizer(
      _ gestureRecognizer: UIGestureRecognizer,
      shouldReceive touch: UITouch
    ) -> Bool {
      false
    }

    func gestureRecognizer(
      _ gestureRecognizer: UIGestureRecognizer,
      shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
      true
    }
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
