import Foundation

public enum AppLocale: String, Codable, CaseIterable, Sendable {
  case zh
  case en

  public var identifier: String {
    switch self {
    case .zh: "zh-Hans"
    case .en: "en"
    }
  }
}

public enum IngredientSource: String, Codable, Sendable {
  case image
  case voice
  case manual
}

public struct Ingredient: Identifiable, Codable, Hashable, Sendable {
  public var id: String
  public var name: String
  public var normalizedName: String?
  public var quantity: String?
  public var source: IngredientSource
  public var confidence: Double?

  public init(
    id: String = "ingredient_\(UUID().uuidString)",
    name: String,
    normalizedName: String? = nil,
    quantity: String? = nil,
    source: IngredientSource = .manual,
    confidence: Double? = nil
  ) {
    self.id = id
    self.name = name
    self.normalizedName = normalizedName
    self.quantity = quantity
    self.source = source
    self.confidence = confidence
  }
}

public struct NameLearningCharacter: Codable, Hashable, Sendable {
  public var character: String
  public var pinyin: String
  public var strokes: Int
  public var structure: String
  public var hint: String

  public init(character: String, pinyin: String, strokes: Int, structure: String, hint: String) {
    self.character = character
    self.pinyin = pinyin
    self.strokes = strokes
    self.structure = structure
    self.hint = hint
  }
}

public struct NameLearning: Codable, Hashable, Sendable {
  public var characters: [NameLearningCharacter]

  public init(characters: [NameLearningCharacter]) {
    self.characters = characters
  }
}

public struct RecipeSummary: Identifiable, Codable, Hashable, Sendable {
  public var id: String
  public var name: String
  public var namePinyin: String?
  public var englishName: String?
  public var nameLearning: NameLearning?
  public var ageRange: String?
  public var difficulty: String?
  public var estimatedTimeMinutes: Int?
  public var servings: Int?
  public var fitReasons: [String]?
  public var riskAlerts: [String]?
  public var nutritionSummary: String?
  public var ingredients: [RecipeIngredient]?
  public var extraIngredients: [String]?
  public var verifiedExclusions: [String]?
  public var canCookWithCurrentIngredients: Bool?

  public init(
    id: String,
    name: String,
    namePinyin: String? = nil,
    englishName: String? = nil,
    nameLearning: NameLearning? = nil,
    ageRange: String? = nil,
    difficulty: String? = nil,
    estimatedTimeMinutes: Int? = nil,
    fitReasons: [String]? = nil,
    riskAlerts: [String]? = nil,
    nutritionSummary: String? = nil,
    ingredients: [RecipeIngredient]? = nil,
    extraIngredients: [String]? = nil,
    canCookWithCurrentIngredients: Bool? = nil
  ) {
    self.id = id
    self.name = name
    self.namePinyin = namePinyin
    self.englishName = englishName
    self.nameLearning = nameLearning
    self.ageRange = ageRange
    self.difficulty = difficulty
    self.estimatedTimeMinutes = estimatedTimeMinutes
    self.fitReasons = fitReasons
    self.riskAlerts = riskAlerts
    self.nutritionSummary = nutritionSummary
    self.ingredients = ingredients
    self.extraIngredients = extraIngredients
    self.canCookWithCurrentIngredients = canCookWithCurrentIngredients
  }
}

public struct RecipeIngredient: Identifiable, Codable, Hashable, Sendable {
  public var name: String
  public var quantity: String
  public var imageURL: String?
  public var id: String { "\(name)|\(quantity)" }

  public init(name: String, quantity: String, imageURL: String? = nil) {
    self.name = name
    self.quantity = quantity
    self.imageURL = imageURL
  }

  enum CodingKeys: String, CodingKey {
    case name, quantity
    case imageURL = "imageUrl"
  }
}

public struct CookingStep: Identifiable, Codable, Hashable, Sendable {
  public var id: String
  public var title: String
  public var description: String
  public var tip: String
  public var riskLevel: String
  public var requiresParentAssist: Bool
  public var childAction: String?
  public var parentAction: String?
  public var expectedResult: String?

  public init(
    id: String,
    title: String,
    description: String,
    tip: String,
    riskLevel: String,
    requiresParentAssist: Bool,
    childAction: String? = nil,
    parentAction: String? = nil,
    expectedResult: String? = nil
  ) {
    self.id = id
    self.title = title
    self.description = description
    self.tip = tip
    self.riskLevel = riskLevel
    self.requiresParentAssist = requiresParentAssist
    self.childAction = childAction
    self.parentAction = parentAction
    self.expectedResult = expectedResult
  }
}

public struct RecipeDetail: Identifiable, Codable, Hashable, Sendable {
  public var id: String
  public var name: String
  public var namePinyin: String?
  public var englishName: String?
  public var nameLearning: NameLearning?
  public var ageRange: String?
  public var difficulty: String?
  public var estimatedTimeMinutes: Int?
  public var fitReasons: [String]?
  public var riskAlerts: [String]?
  public var nutritionSummary: String?
  public var extraIngredients: [String]?
  public var verifiedExclusions: [String]?
  public var canCookWithCurrentIngredients: Bool?
  public var prepTimeMinutes: Int
  public var cookTimeMinutes: Int
  public var ingredients: [RecipeIngredient]
  public var steps: [CookingStep]

  public init(
    id: String,
    name: String,
    namePinyin: String? = nil,
    englishName: String? = nil,
    nameLearning: NameLearning? = nil,
    ageRange: String? = nil,
    difficulty: String? = nil,
    estimatedTimeMinutes: Int? = nil,
    fitReasons: [String]? = nil,
    riskAlerts: [String]? = nil,
    nutritionSummary: String? = nil,
    extraIngredients: [String]? = nil,
    canCookWithCurrentIngredients: Bool? = nil,
    prepTimeMinutes: Int,
    cookTimeMinutes: Int,
    ingredients: [RecipeIngredient],
    steps: [CookingStep]
  ) {
    self.id = id
    self.name = name
    self.namePinyin = namePinyin
    self.englishName = englishName
    self.nameLearning = nameLearning
    self.ageRange = ageRange
    self.difficulty = difficulty
    self.estimatedTimeMinutes = estimatedTimeMinutes
    self.fitReasons = fitReasons
    self.riskAlerts = riskAlerts
    self.nutritionSummary = nutritionSummary
    self.extraIngredients = extraIngredients
    self.canCookWithCurrentIngredients = canCookWithCurrentIngredients
    self.prepTimeMinutes = prepTimeMinutes
    self.cookTimeMinutes = cookTimeMinutes
    self.ingredients = ingredients
    self.steps = steps
  }
}

public struct IngredientKnowledge: Codable, Hashable, Sendable {
  public var name: String
  public var nutritionValues: [String]
  public var origin: String
  public var growingClimate: String
  public var seasonalAvailability: String?
  public var bestPairings: [String]
  public var kidFact: String
  public var safetyNote: String

  public init(
    name: String,
    nutritionValues: [String],
    origin: String,
    growingClimate: String,
    seasonalAvailability: String? = nil,
    bestPairings: [String],
    kidFact: String,
    safetyNote: String
  ) {
    self.name = name
    self.nutritionValues = nutritionValues
    self.origin = origin
    self.growingClimate = growingClimate
    self.seasonalAvailability = seasonalAvailability
    self.bestPairings = bestPairings
    self.kidFact = kidFact
    self.safetyNote = safetyNote
  }
}

public struct SeasonalSuggestion: Identifiable, Codable, Hashable, Sendable {
  public var name: String
  public var reason: String
  public var id: String { "\(name)-\(reason)" }
}

public struct CookingVideo: Identifiable, Codable, Hashable, Sendable {
  public var id: String
  public var recipeName: String
  public var recipeAliases: [String]
  public var ingredients: [String]
  public var videoURL: String
  public var coverURL: String
  public var durationSeconds: Int
  public var resolution: String

  enum CodingKeys: String, CodingKey {
    case id, recipeName, recipeAliases, ingredients, durationSeconds, resolution
    case videoURL = "videoUrl"
    case coverURL = "coverUrl"
  }
}

public enum ChatRole: String, Codable, Sendable {
  case user
  case assistant
}

public enum MessageDeliveryState: String, Codable, Hashable, Sendable {
  case streaming
  case complete
  case cancelled
  case failed
}

public struct ChatMessage: Identifiable, Codable, Hashable, Sendable {
  public var id: String
  public var role: ChatRole
  public var text: String
  public var createdAt: Date
  public var imageAssetID: String?
  public var ingredients: [Ingredient]
  public var recipes: [RecipeSummary]
  public var deliveryState: MessageDeliveryState?

  public init(
    id: String = "message_\(UUID().uuidString)",
    role: ChatRole,
    text: String,
    createdAt: Date = .now,
    imageAssetID: String? = nil,
    ingredients: [Ingredient] = [],
    recipes: [RecipeSummary] = [],
    deliveryState: MessageDeliveryState? = .complete
  ) {
    self.id = id
    self.role = role
    self.text = text
    self.createdAt = createdAt
    self.imageAssetID = imageAssetID
    self.ingredients = ingredients
    self.recipes = recipes
    self.deliveryState = deliveryState
  }

  public var effectiveDeliveryState: MessageDeliveryState { deliveryState ?? .complete }
}

public struct ChatSession: Identifiable, Codable, Hashable, Sendable {
  public var id: String
  public var title: String
  public var createdAt: Date
  public var updatedAt: Date
  public var childContext: String
  public var ingredients: [Ingredient]
  public var messages: [ChatMessage]

  public init(
    id: String = "session_\(UUID().uuidString)",
    title: String = "新对话",
    createdAt: Date = .now,
    updatedAt: Date = .now,
    childContext: String = "",
    ingredients: [Ingredient] = [],
    messages: [ChatMessage] = []
  ) {
    self.id = id
    self.title = title
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.childContext = childContext
    self.ingredients = ingredients
    self.messages = messages
  }
}

public struct FavoriteRecipe: Identifiable, Codable, Hashable, Sendable {
  public var id: String { recipe.id }
  public var recipe: RecipeSummary
  public var sessionID: String?
  public var createdAt: Date

  public init(recipe: RecipeSummary, sessionID: String?, createdAt: Date = .now) {
    self.recipe = recipe
    self.sessionID = sessionID
    self.createdAt = createdAt
  }
}

public struct RecommendationResponse: Codable, Sendable {
  public var recipes: [RecipeSummary]
  public var recipeDetails: [RecipeDetail]?
  public var filteredAllergens: [String]?
  public var sortBy: String?
}

public enum JSONValue: Codable, Hashable, Sendable {
  case string(String)
  case number(Double)
  case bool(Bool)
  case object([String: JSONValue])
  case array([JSONValue])
  case null

  public init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    if container.decodeNil() {
      self = .null
    } else if let value = try? container.decode(Bool.self) {
      self = .bool(value)
    } else if let value = try? container.decode(Double.self) {
      self = .number(value)
    } else if let value = try? container.decode(String.self) {
      self = .string(value)
    } else if let value = try? container.decode([String: JSONValue].self) {
      self = .object(value)
    } else {
      self = .array(try container.decode([JSONValue].self))
    }
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    switch self {
    case .string(let value): try container.encode(value)
    case .number(let value): try container.encode(value)
    case .bool(let value): try container.encode(value)
    case .object(let value): try container.encode(value)
    case .array(let value): try container.encode(value)
    case .null: try container.encodeNil()
    }
  }
}

public struct StreamProps: Codable, Hashable, Sendable {
  public var data: JSONValue?
}

/// A bounded record of public milestones. Never retain provider output or the request here.
public struct ReplyProgress: Codable, Sendable {
  public struct Stage: Codable, Equatable, Sendable {
    public let code: String
    public let message: String
    public let milliseconds: Int
  }
  public let started: Date
  public private(set) var stages: [Stage] = []
  public private(set) var duration: TimeInterval?

  public init(started: Date = .now) { self.started = started }

  public func seconds(at date: Date) -> Int {
    max(0, Int(duration ?? date.timeIntervalSince(started)))
  }

  public mutating func record(_ event: StreamEvent, at date: Date = .now) {
    guard event.type == "status", let message = event.message else { return }
    record(event.code ?? "status", message, at: date)
  }

  public mutating func record(_ code: String, _ message: String, at date: Date = .now) {
    guard duration == nil, !message.isEmpty, stages.count < 32 else { return }
    if stages.last?.code == code && stages.last?.message == message { return }
    let elapsed = max(0, Int(date.timeIntervalSince(started) * 1000))
    stages.append(Stage(code: code, message: String(message.prefix(180)), milliseconds: elapsed))
  }

  public mutating func complete(at date: Date = .now) {
    if duration == nil { duration = max(0, date.timeIntervalSince(started)) }
  }
}

public struct StreamEvent: Codable, Hashable, Sendable {
  public var elapsedMs: Int?
  public var type: String
  public var code: String?
  public var id: String?
  public var delta: String?
  public var cardType: String?
  public var props: StreamProps?
  public var message: String?
}

public enum AppRoute: Codable, Hashable, Sendable {
  case addIngredients([Ingredient])
  case findRecipes(text: String, locale: AppLocale)
  case openRecipe(id: String)
}

extension JSONValue {
  public func decode<T: Decodable>(_ type: T.Type, decoder: JSONDecoder = JSONDecoder()) throws -> T
  {
    try decoder.decode(type, from: JSONEncoder().encode(self))
  }
}
