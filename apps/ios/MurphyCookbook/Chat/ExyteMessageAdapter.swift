import ExyteChat
import MurphyCore

enum ExyteMessageAdapter {
  private static let currentUser = User(
    id: "murphy-user",
    name: "嘉宝",
    avatarURL: nil,
    isCurrentUser: true
  )

  private static let murphy = User(
    id: "murphy-agent",
    name: "Murphy",
    avatarURL: nil,
    isCurrentUser: false
  )

  static func messages(from messages: [ChatMessage]) -> [ExyteChat.Message] {
    messages.map(message(from:))
  }

  static func message(from message: ChatMessage) -> ExyteChat.Message {
    var customData: [String: any Sendable] = [
      "murphy-role": message.role.rawValue,
      "murphy-delivery-state": message.effectiveDeliveryState.rawValue,
    ]
    if let imageAssetID = message.imageAssetID {
      customData["murphy-image-asset-id"] = imageAssetID
    }
    return ExyteChat.Message(
      id: message.id,
      user: message.role == .user ? currentUser : murphy,
      status: status(for: message.effectiveDeliveryState),
      createdAt: message.createdAt,
      text: message.text,
      customData: customData
    )
  }

  private static func status(for state: MessageDeliveryState) -> ExyteChat.Message.Status {
    switch state {
    case .streaming: .sending
    case .complete, .cancelled, .failed: .sent
    }
  }
}
