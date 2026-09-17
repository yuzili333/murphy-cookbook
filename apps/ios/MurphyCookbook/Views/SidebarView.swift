import MurphyCore
import SwiftUI

struct SidebarView: View {
  let model: AppModel
  let onSelection: () -> Void
  @State private var searchText = ""

  private var filteredSessions: [ChatSession] {
    let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return model.sessions }
    return model.sessions.filter { session in
      model.conversationTitle(for: session).localizedCaseInsensitiveContains(query)
        || session.messages.contains { $0.text.localizedCaseInsensitiveContains(query) }
    }
  }

  var body: some View {
    List(selection: activeSessionBinding) {
      Section {
        ForEach(filteredSessions) { session in
          ConversationRow(
            sessionID: session.id,
            title: model.conversationTitle(for: session),
            isSelected: session.id == model.activeSessionID,
            deleteTitle: model.text("删除对话", "Delete conversation"),
            onDelete: { delete(session.id) }
          )
          .tag(session.id)
          .swipeActions {
            Button(role: .destructive) {
              delete(session.id)
            } label: {
              Label(model.text("删除", "Delete"), systemImage: "trash")
            }
          }
          .contextMenu {
            Button(role: .destructive) {
              delete(session.id)
            } label: {
              Label(model.text("删除对话", "Delete Conversation"), systemImage: "trash")
            }
          }
        }
      } header: {
        Text(model.text("最近对话", "Recent Conversations"))
      }
    }
    .listStyle(.sidebar)
    .scrollContentBackground(.hidden)
    .background(MurphyTheme.background)
    .searchable(
      text: $searchText,
      placement: .sidebar,
      prompt: model.text("搜索对话", "Search conversations")
    )
    .navigationTitle(model.text("对话", "Conversations"))
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button(action: createConversation) {
          Image(systemName: "square.and.pencil")
        }
        .accessibilityLabel(model.text("新建对话", "New conversation"))
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("history-sidebar")
    .tint(MurphyTheme.primary)
  }

  private var activeSessionBinding: Binding<String?> {
    Binding(
      get: { model.activeSessionID },
      set: { id in
        guard let id else { return }
        model.selectConversation(id: id)
        onSelection()
      }
    )
  }

  private func createConversation() {
    model.createConversation()
    onSelection()
  }

  private func delete(_ id: String) {
    Task { await model.deleteConversation(id: id) }
  }
}

private struct ConversationRow: View {
  let sessionID: String
  let title: String
  let isSelected: Bool
  let deleteTitle: String
  let onDelete: () -> Void

  var body: some View {
    HStack(spacing: 8) {
      Text(title)
        .font(.system(.headline, design: .serif, weight: .semibold))
        .foregroundStyle(.primary)
        .lineLimit(1)

      Spacer(minLength: 4)

      Button(role: .destructive, action: onDelete) {
        Image(systemName: "trash")
          .frame(width: 44, height: 44)
          .contentShape(Rectangle())
      }
      .buttonStyle(.borderless)
      .foregroundStyle(.secondary)
      .accessibilityLabel(deleteTitle)
      .accessibilityIdentifier("delete-conversation-\(sessionID)")
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, 2)
    .contentShape(Rectangle())
    .hoverEffect(.highlight)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}
