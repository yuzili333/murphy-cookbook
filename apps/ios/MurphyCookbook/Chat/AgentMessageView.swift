import MurphyCore
import SwiftStreamingMarkdown
import SwiftUI
import UIKit

struct AgentMessageView: View {
  let model: AppModel
  let message: ChatMessage
  let markdownStore: AgentMarkdownStore
  let speech: SpeechPlaybackService
  let showsIngredientControls: Bool
  let layoutMode: MurphyLayoutMode

  var body: some View {
    Group {
      if message.role == .user {
        userRow
      } else {
        assistantRow
      }
    }
    .frame(maxWidth: layoutMode.contentMaxWidth)
    .frame(maxWidth: .infinity)
    .padding(.horizontal, layoutMode.horizontalPadding)
    .padding(.vertical, 8)
    .contextMenu { messageMenu }
    .accessibilityElement(children: .contain)
  }

  private var userRow: some View {
    HStack(alignment: .top, spacing: 10) {
      Spacer(minLength: layoutMode == .landscape ? 180 : 72)
      VStack(alignment: .trailing, spacing: 5) {
        Text(model.text("嘉宝", "Jiabo"))
          .font(.caption.weight(.semibold))
          .foregroundStyle(MurphyTheme.primary.opacity(0.82))
          .accessibilityIdentifier("current-user-name")
        UserMessageBubble(message: message)
      }
      JiaboAvatar(model: model)
    }
  }

  private var assistantRow: some View {
    HStack(alignment: .top, spacing: 10) {
      MurphyAvatar()
      AgentResponseContent(
        model: model,
        message: message,
        markdownStore: markdownStore,
        speech: speech,
        showsIngredientControls: showsIngredientControls
      )
      .frame(
        maxWidth: message.recipes.isEmpty
          ? (layoutMode == .landscape ? 760 : 680)
          : .infinity,
        alignment: .leading
      )
      Spacer(minLength: message.recipes.isEmpty ? (layoutMode == .landscape ? 96 : 32) : 0)
    }
  }

  @ViewBuilder
  private var messageMenu: some View {
    Button {
      UIPasteboard.general.string = visibleText
    } label: {
      Label(model.text("复制", "Copy"), systemImage: "doc.on.doc")
    }
    if message.role == .assistant {
      Button {
        speech.speak(visibleText, locale: model.isEnglish ? "en-US" : "zh-CN")
      } label: {
        Label(model.text("朗读", "Read Aloud"), systemImage: "speaker.wave.2")
      }
    }
  }

  private var visibleText: String {
    model.streamingMessageID == message.id
      ? model.streamingText
      : model.localizedMessageText(for: message)
  }
}

private struct JiaboAvatar: View {
  let model: AppModel
  @ScaledMetric(relativeTo: .body) private var avatarSize = 42.0

  var body: some View {
    Image("JiaboAvatar")
      .resizable()
      .scaledToFit()
      .padding(3)
      .frame(width: avatarSize, height: avatarSize)
      .background(MurphyTheme.raisedSurface, in: Circle())
      .clipShape(Circle())
      .overlay {
        Circle().stroke(MurphyTheme.pageEdge.opacity(0.8), lineWidth: 1)
      }
      .shadow(color: MurphyTheme.shadow.opacity(0.08), radius: 5, y: 2)
      .accessibilityLabel(model.text("嘉宝", "Jiabo"))
      .accessibilityIdentifier("current-user-avatar")
  }
}

private struct MurphyAvatar: View {
  @ScaledMetric(relativeTo: .body) private var avatarSize = 42.0

  var body: some View {
    Image("MurphyAvatar")
      .resizable()
      .scaledToFill()
      .frame(width: avatarSize, height: avatarSize)
      .clipShape(Circle())
      .overlay {
        Circle().stroke(MurphyTheme.pageEdge.opacity(0.8), lineWidth: 1)
      }
      .shadow(color: MurphyTheme.shadow.opacity(0.08), radius: 5, y: 2)
      .accessibilityHidden(true)
  }
}

private struct UserMessageBubble: View {
  let message: ChatMessage

  var body: some View {
    VStack(alignment: .trailing, spacing: 8) {
      if let imageID = message.imageAssetID {
        StoredImageView(id: imageID)
      }
      if !message.text.isEmpty {
        Text(message.text)
          .font(.body)
          .foregroundStyle(.primary)
          .textSelection(.enabled)
      }
    }
    .padding(.horizontal, 17)
    .padding(.vertical, 13)
    .background(
      MurphyTheme.userBubble,
      in: RoundedRectangle(cornerRadius: 22, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 22, style: .continuous)
        .stroke(MurphyTheme.primary.opacity(0.12), lineWidth: 1)
    }
    .shadow(color: MurphyTheme.shadow.opacity(0.05), radius: 8, y: 3)
    .frame(maxWidth: 620, alignment: .trailing)
  }
}

private struct AgentResponseContent: View {
  let model: AppModel
  let message: ChatMessage
  let markdownStore: AgentMarkdownStore
  let speech: SpeechPlaybackService
  let showsIngredientControls: Bool

  private var isStreaming: Bool {
    model.streamingMessageID == message.id && message.effectiveDeliveryState == .streaming
  }

  private var usesRecipeSurface: Bool {
    isStreaming
      || message.effectiveDeliveryState == .failed
      || message.effectiveDeliveryState == .cancelled
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      if let imageID = message.imageAssetID {
        StoredImageView(id: imageID)
      }
      if message.recipes.isEmpty || isStreaming {
        markdownContent
      }
      if showsIngredientControls {
        IngredientConfirmationMessageView(model: model)
      }
      if !message.recipes.isEmpty && !isStreaming {
        Text(
          model.text(
            "可以做这 \(message.recipes.count) 道菜：",
            "Here are \(message.recipes.count) recipes you can make:"
          )
        )
        .font(.headline)
        .foregroundStyle(.primary)
        .padding(.leading, 2)
      }
      ForEach(message.recipes) { recipe in
        RecipeMessagePanel(
          model: model,
          recipe: recipe,
          speech: speech
        )
      }
      DeliveryStateFooter(model: model, message: message)
    }
    .padding(usesRecipeSurface ? 20 : message.recipes.isEmpty ? 14 : 0)
    .background(
      usesRecipeSurface || message.recipes.isEmpty
        ? MurphyTheme.raisedSurface
        : Color.clear,
      in: RoundedRectangle(cornerRadius: usesRecipeSurface ? 24 : 20, style: .continuous)
    )
    .overlay {
      if usesRecipeSurface || message.recipes.isEmpty {
        RoundedRectangle(
          cornerRadius: usesRecipeSurface ? 24 : 20,
          style: .continuous
        )
        .stroke(MurphyTheme.pageEdge.opacity(0.58), lineWidth: 1)
      }
    }
    .shadow(
      color: usesRecipeSurface || message.recipes.isEmpty
        ? MurphyTheme.shadow.opacity(0.055)
        : .clear,
      radius: 12,
      y: 4
    )
    .frame(maxWidth: message.recipes.isEmpty ? 700 : .infinity, alignment: .leading)
  }

  @ViewBuilder
  private var markdownContent: some View {
    if isStreaming {
      if model.streamingText.isEmpty {
        HStack(spacing: 10) {
          ProgressView()
          Text(model.text("正在组织菜谱…", "Preparing your recipe…"))
            .foregroundStyle(.secondary)
        }
      } else {
        StreamedMarkdownView(
          source: markdownStore.source(
            for: message.id,
            initialText: model.streamingText
          )
        )
      }
    } else if !message.text.isEmpty {
      MarkdownView(text: model.localizedMessageText(for: message))
        .textSelection(.enabled)
    }
  }
}

private struct DeliveryStateFooter: View {
  let model: AppModel
  let message: ChatMessage

  @ViewBuilder
  var body: some View {
    switch message.effectiveDeliveryState {
    case .streaming:
      EmptyView()
    case .complete:
      EmptyView()
    case .cancelled:
      stateRow(
        title: model.text("已停止生成", "Generation stopped"),
        systemImage: "stop.circle",
        tint: .secondary
      )
    case .failed:
      stateRow(
        title: model.text("生成失败", "Generation failed"),
        systemImage: "exclamationmark.circle",
        tint: .orange
      )
    }
  }

  private func stateRow(title: String, systemImage: String, tint: Color) -> some View {
    HStack {
      Label(title, systemImage: systemImage)
        .font(.caption)
        .foregroundStyle(tint)
      Spacer()
      if model.retryRequests[message.id] != nil {
        Button(model.text("重试", "Retry")) {
          model.retryStream(messageID: message.id)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .accessibilityIdentifier("retry-stream-\(message.id)")
      }
    }
  }
}

struct StoredImageView: View {
  let id: String
  @State private var image: UIImage?

  var body: some View {
    Group {
      if let image {
        Image(uiImage: image)
          .resizable()
          .scaledToFit()
      } else {
        ProgressView()
      }
    }
    .frame(maxWidth: 360, maxHeight: 260)
    .clipShape(RoundedRectangle(cornerRadius: MurphyTheme.compactRadius, style: .continuous))
    .task {
      let url = await ImageStore.shared.url(for: id)
      image = UIImage(contentsOfFile: url.path)
    }
  }
}
