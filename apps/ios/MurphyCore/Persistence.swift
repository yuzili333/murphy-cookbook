import Foundation
import SwiftData

@Model
public final class SessionRecord {
  @Attribute(.unique) public var id: String
  public var title: String
  public var createdAt: Date
  public var updatedAt: Date
  @Attribute(.externalStorage) public var payload: Data

  public init(session: ChatSession, encoder: JSONEncoder = JSONEncoder()) throws {
    id = session.id
    title = session.title
    createdAt = session.createdAt
    updatedAt = session.updatedAt
    payload = try encoder.encode(session)
  }

  public func update(from session: ChatSession, encoder: JSONEncoder = JSONEncoder()) throws {
    title = session.title
    createdAt = session.createdAt
    updatedAt = session.updatedAt
    payload = try encoder.encode(session)
  }
}

@Model
public final class FavoriteRecord {
  @Attribute(.unique) public var id: String
  public var sessionID: String?
  public var createdAt: Date
  @Attribute(.externalStorage) public var payload: Data

  public init(favorite: FavoriteRecipe, encoder: JSONEncoder = JSONEncoder()) throws {
    id = favorite.id
    sessionID = favorite.sessionID
    createdAt = favorite.createdAt
    payload = try encoder.encode(favorite)
  }
}

@Model
public final class CacheRecord {
  @Attribute(.unique) public var id: String
  public var kind: String
  public var expiresAt: Date
  @Attribute(.externalStorage) public var payload: Data

  public init(id: String, kind: String, expiresAt: Date, payload: Data) {
    self.id = id
    self.kind = kind
    self.expiresAt = expiresAt
    self.payload = payload
  }
}

@MainActor
public final class ChatRepository {
  private let context: ModelContext
  private let encoder = JSONEncoder()
  private let decoder = JSONDecoder()

  public init(context: ModelContext) {
    self.context = context
  }

  public func load() throws -> [ChatSession] {
    let records = try context.fetch(
      FetchDescriptor<SessionRecord>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]))
    return records.prefix(30).compactMap { try? decoder.decode(ChatSession.self, from: $0.payload) }
  }

  public func save(_ session: ChatSession) throws {
    let existing = try context.fetch(FetchDescriptor<SessionRecord>()).first { $0.id == session.id }
    var trimmed = session
    trimmed.messages = Array(session.messages.suffix(40))
    if let existing {
      try existing.update(from: trimmed, encoder: encoder)
    } else {
      context.insert(try SessionRecord(session: trimmed, encoder: encoder))
    }
    try trim()
    try context.save()
  }

  public func delete(id: String) throws {
    let records = try context.fetch(FetchDescriptor<SessionRecord>()).filter { $0.id == id }
    records.forEach(context.delete)
    try context.save()
  }

  private func trim() throws {
    let records = try context.fetch(
      FetchDescriptor<SessionRecord>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]))
    for record in records.dropFirst(30) { context.delete(record) }
  }
}

@MainActor
public final class FavoriteRepository {
  private let context: ModelContext
  private let encoder = JSONEncoder()
  private let decoder = JSONDecoder()

  public init(context: ModelContext) {
    self.context = context
  }

  public func load() throws -> [FavoriteRecipe] {
    let records = try context.fetch(
      FetchDescriptor<FavoriteRecord>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))
    return records.prefix(20).compactMap {
      try? decoder.decode(FavoriteRecipe.self, from: $0.payload)
    }
  }

  public func toggle(recipe: RecipeSummary, sessionID: String?) throws -> [FavoriteRecipe] {
    let records = try context.fetch(FetchDescriptor<FavoriteRecord>())
    if let existing = records.first(where: { $0.id == recipe.id }) {
      context.delete(existing)
    } else {
      context.insert(
        try FavoriteRecord(
          favorite: FavoriteRecipe(recipe: recipe, sessionID: sessionID), encoder: encoder))
    }
    let remaining = try context.fetch(
      FetchDescriptor<FavoriteRecord>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))
    for record in remaining.dropFirst(20) { context.delete(record) }
    try context.save()
    return try load()
  }
}

@MainActor
public final class CacheRepository {
  private let context: ModelContext
  private let encoder = JSONEncoder()
  private let decoder = JSONDecoder()
  public static let timeToLive: TimeInterval = 3 * 24 * 60 * 60

  public init(context: ModelContext) {
    self.context = context
  }

  public func value<Value: Decodable>(for key: String, kind: String, as type: Value.Type) throws
    -> Value?
  {
    try removeExpired()
    guard
      let record = try context.fetch(FetchDescriptor<CacheRecord>()).first(where: {
        $0.id == "\(kind):\(key)"
      })
    else {
      return nil
    }
    return try decoder.decode(type, from: record.payload)
  }

  public func set<Value: Encodable>(_ value: Value, for key: String, kind: String) throws {
    let id = "\(kind):\(key)"
    let records = try context.fetch(FetchDescriptor<CacheRecord>())
    records.filter { $0.id == id }.forEach(context.delete)
    context.insert(
      CacheRecord(
        id: id,
        kind: kind,
        expiresAt: Date().addingTimeInterval(Self.timeToLive),
        payload: try encoder.encode(value)
      ))
    let current = try context.fetch(
      FetchDescriptor<CacheRecord>(sortBy: [SortDescriptor(\.expiresAt, order: .reverse)]))
    for record in current.dropFirst(80) { context.delete(record) }
    try context.save()
  }

  public func removeExpired(now: Date = .now) throws {
    let records = try context.fetch(FetchDescriptor<CacheRecord>()).filter { $0.expiresAt <= now }
    records.forEach(context.delete)
    if !records.isEmpty { try context.save() }
  }
}

@MainActor
public final class PersistenceController {
  public let container: ModelContainer
  public let chats: ChatRepository
  public let favorites: FavoriteRepository
  public let cache: CacheRepository

  public init(inMemory: Bool = false) throws {
    let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
    container = try ModelContainer(
      for: SessionRecord.self,
      FavoriteRecord.self,
      CacheRecord.self,
      configurations: configuration
    )
    chats = ChatRepository(context: container.mainContext)
    favorites = FavoriteRepository(context: container.mainContext)
    cache = CacheRepository(context: container.mainContext)
  }
}

public actor ImageStore {
  public static let shared = ImageStore()
  private let root: URL

  public init(fileManager: FileManager = .default) {
    let base =
      fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? fileManager.temporaryDirectory
    root = base.appendingPathComponent("MurphyCookbook/Images", isDirectory: true)
    try? fileManager.createDirectory(at: root, withIntermediateDirectories: true)
  }

  public func save(_ data: Data, preferredExtension: String = "jpg") throws -> String {
    let id = "\(UUID().uuidString).\(preferredExtension)"
    try data.write(to: root.appendingPathComponent(id), options: .atomic)
    return id
  }

  public func url(for id: String) -> URL { root.appendingPathComponent(id) }

  public func delete(ids: Set<String>) {
    for id in ids { try? FileManager.default.removeItem(at: root.appendingPathComponent(id)) }
  }
}

public struct IntentFavoriteSnapshot: Identifiable, Codable, Hashable, Sendable {
  public let id: String
  public let name: String
  public let englishName: String?
  public let minutes: Int?
}

public actor IntentHandoffStore {
  public static let shared = IntentHandoffStore()
  private let defaults = UserDefaults.standard
  private let encoder = JSONEncoder()
  private let decoder = JSONDecoder()
  private let routesKey = "murphy.intent.routes.v1"
  private let favoritesKey = "murphy.intent.favorites.v1"

  public func enqueue(_ route: AppRoute) {
    var routes: [AppRoute] = []
    if let data = defaults.data(forKey: routesKey) {
      routes = (try? decoder.decode([AppRoute].self, from: data)) ?? []
    }
    routes.append(route)
    defaults.set(try? encoder.encode(Array(routes.suffix(10))), forKey: routesKey)
  }

  public func consumeRoutes() -> [AppRoute] {
    defer { defaults.removeObject(forKey: routesKey) }
    guard let data = defaults.data(forKey: routesKey) else { return [] }
    return (try? decoder.decode([AppRoute].self, from: data)) ?? []
  }

  public func updateFavorites(_ favorites: [FavoriteRecipe]) {
    let snapshots = favorites.map {
      IntentFavoriteSnapshot(
        id: $0.recipe.id,
        name: $0.recipe.name,
        englishName: $0.recipe.englishName,
        minutes: $0.recipe.estimatedTimeMinutes
      )
    }
    defaults.set(try? encoder.encode(snapshots), forKey: favoritesKey)
  }

  public func favoriteSnapshots() -> [IntentFavoriteSnapshot] {
    guard let data = defaults.data(forKey: favoritesKey) else { return [] }
    return (try? decoder.decode([IntentFavoriteSnapshot].self, from: data)) ?? []
  }
}

@MainActor
public enum IntentSessionWriter {
  @discardableResult
  public static func addIngredients(
    _ ingredients: [Ingredient],
    defaults: UserDefaults = .standard
  ) throws -> Int {
    let persistence = try PersistenceController()
    var sessions = try persistence.chats.load()
    let requestedID = defaults.string(forKey: "murphy.active-session")
    let targetIndex = sessions.firstIndex(where: { $0.id == requestedID }) ?? sessions.indices.first

    if sessions.isEmpty {
      sessions = [ChatSession()]
    }
    let index = targetIndex ?? sessions.startIndex
    var added = 0
    for ingredient in ingredients {
      guard sessions[index].ingredients.count < 10 else { break }
      let normalized = ingredient.normalizedName ?? ingredient.name
      let exists = sessions[index].ingredients.contains {
        ($0.normalizedName ?? $0.name).localizedCaseInsensitiveCompare(normalized) == .orderedSame
      }
      guard !exists else { continue }
      sessions[index].ingredients.append(ingredient)
      added += 1
    }
    sessions[index].updatedAt = .now
    try persistence.chats.save(sessions[index])
    defaults.set(sessions[index].id, forKey: "murphy.active-session")
    return added
  }
}
