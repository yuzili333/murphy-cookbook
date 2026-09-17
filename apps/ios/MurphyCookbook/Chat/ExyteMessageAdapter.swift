import ExyteChat
import MurphyCore

enum ExyteMessageAdapter {
  private static let murphy = User(
    id: "murphy-agent",
    name: "Murphy",
    avatarURL: nil,
    isCurrentUser: false
  )

  static func messages(from messages: [ChatMessage], currentUserName: String = "嘉宝")
    -> [ExyteChat.Message]
  {
    messages.map { message(from: $0, currentUserName: currentUserName) }
  }

  static func message(from message: ChatMessage, currentUserName: String = "嘉宝")
    -> ExyteChat.Message
  {
    var customData: [String: any Sendable] = [
      "murphy-role": message.role.rawValue,
      "murphy-delivery-state": message.effectiveDeliveryState.rawValue,
    ]
    if let imageAssetID = message.imageAssetID {
      customData["murphy-image-asset-id"] = imageAssetID
    }
    return ExyteChat.Message(
      id: message.id,
      user: message.role == .user ? currentUser(named: currentUserName) : murphy,
      status: status(for: message.effectiveDeliveryState),
      createdAt: message.createdAt,
      text: message.text,
      customData: customData
    )
  }

  private static func currentUser(named name: String) -> User {
    User(
      id: "murphy-user",
      name: name,
      avatarURL: nil,
      isCurrentUser: true
    )
  }

  private static func status(for state: MessageDeliveryState) -> ExyteChat.Message.Status {
    switch state {
    case .streaming: .sending
    case .complete, .cancelled, .failed: .sent
    }
  }
}
