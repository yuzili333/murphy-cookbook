import Foundation
import SwiftStreamingMarkdown

final class AgentMarkdownSource: StreamedMarkdownSource, @unchecked Sendable {
  let text: AsyncStream<String>
  private let continuation: AsyncStream<String>.Continuation

  init(initialText: String = "") {
    let pair = AsyncStream<String>.makeStream(bufferingPolicy: .bufferingNewest(1))
    text = pair.stream
    continuation = pair.continuation
    if !initialText.isEmpty { continuation.yield(initialText) }
  }

  func update(_ value: String) {
    continuation.yield(value)
  }

  deinit {
    continuation.finish()
  }
}

@MainActor
final class AgentMarkdownStore {
  private var sources: [String: AgentMarkdownSource] = [:]

  func source(for messageID: String, initialText: String) -> AgentMarkdownSource {
    if let source = sources[messageID] { return source }
    let source = AgentMarkdownSource(initialText: initialText)
    sources[messageID] = source
    return source
  }

  func update(messageID: String?, text: String) {
    guard let messageID else { return }
    source(for: messageID, initialText: text).update(text)
  }

  func retain(messageIDs: Set<String>) {
    sources = sources.filter { messageIDs.contains($0.key) }
  }
}
