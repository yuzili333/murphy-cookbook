import AppIntents
import Foundation
import MurphyCore

public enum IntentLocale: String, AppEnum {
  case chinese
  case english

  public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Language"
  public static let caseDisplayRepresentations: [IntentLocale: DisplayRepresentation] = [
    .chinese: "中文",
    .english: "English",
  ]

  var appLocale: AppLocale { self == .chinese ? .zh : .en }
}

public struct RecipeEntity: AppEntity, Identifiable, Hashable {
  public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Saved Recipe"
  public static let defaultQuery = RecipeEntityQuery()

  public let id: String
  public let name: String
  public let englishName: String?
  public let minutes: Int?

  public var displayRepresentation: DisplayRepresentation {
    let subtitle = [englishName, minutes.map { "\($0) min" }].compactMap { $0 }.joined(
      separator: " · ")
    if subtitle.isEmpty {
      return DisplayRepresentation(title: "\(name)")
    }
    return DisplayRepresentation(title: "\(name)", subtitle: "\(subtitle)")
  }

  init(snapshot: IntentFavoriteSnapshot) {
    id = snapshot.id
    name = snapshot.name
    englishName = snapshot.englishName
    minutes = snapshot.minutes
  }

  public init(id: String, name: String, englishName: String? = nil, minutes: Int? = nil) {
    self.id = id
    self.name = name
    self.englishName = englishName
    self.minutes = minutes
  }
}

public struct RecipeEntityQuery: EntityQuery {
  public init() {}

  public func entities(for identifiers: [RecipeEntity.ID]) async throws -> [RecipeEntity] {
    await IntentHandoffStore.shared.favoriteSnapshots()
      .filter { identifiers.contains($0.id) }
      .map(RecipeEntity.init)
  }

  public func suggestedEntities() async throws -> [RecipeEntity] {
    await IntentHandoffStore.shared.favoriteSnapshots().map(RecipeEntity.init)
  }
}

public struct AddIngredientsIntent: AppIntent {
  public static let title: LocalizedStringResource = "Add Ingredients"
  public static let description = IntentDescription(
    "Recognize ingredients and add them to the current Murphy conversation.")
  public static let openAppWhenRun = false

  @Parameter(title: "Ingredients", inputConnectionBehavior: .connectToPreviousIntentResult)
  public var ingredients: String

  public init() {}

  public func perform() async throws -> some IntentResult & ProvidesDialog {
    let query = ingredients.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return .result(dialog: "Please provide some ingredients.") }
    do {
      let parsed = Array(try await APIClient.configured().parseIngredients(text: query).prefix(10))
      let added = try await IntentSessionWriter.addIngredients(parsed)
      await IntentHandoffStore.shared.enqueue(.addIngredients(parsed))
      return .result(dialog: "Added \(added) ingredient(s) to Murphy.")
    } catch {
      return .result(dialog: "Murphy could not add those ingredients. Please try again.")
    }
  }
}

public struct FindRecipesIntent: AppIntent {
  public static let title: LocalizedStringResource = "Find Recipes"
  public static let description = IntentDescription(
    "Open Murphy with ingredients ready for confirmation.")
  public static let openAppWhenRun = true

  @available(iOS 26.0, *)
  public static var supportedModes: IntentModes { [.foreground(.immediate)] }

  @Parameter(title: "Ingredients", inputConnectionBehavior: .connectToPreviousIntentResult)
  public var ingredients: String

  @Parameter(title: "Language", default: .chinese)
  public var locale: IntentLocale

  public init() {}

  public func perform() async throws -> some IntentResult {
    await IntentHandoffStore.shared.enqueue(
      .findRecipes(text: ingredients, locale: locale.appLocale))
    return .result()
  }
}

public struct OpenSavedRecipeIntent: AppIntent {
  public static let title: LocalizedStringResource = "Open Saved Recipe"
  public static let description = IntentDescription("Open a saved recipe in Murphy.")
  public static let openAppWhenRun = true

  @available(iOS 26.0, *)
  public static var supportedModes: IntentModes { [.foreground(.immediate)] }

  @Parameter(title: "Recipe")
  public var recipe: RecipeEntity

  public init() {}

  public func perform() async throws -> some IntentResult {
    await IntentHandoffStore.shared.enqueue(.openRecipe(id: recipe.id))
    return .result()
  }
}

public struct MurphyShortcuts: AppShortcutsProvider {
  public static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: AddIngredientsIntent(),
      phrases: [
        "Add ingredients with \(.applicationName)",
        "在 \(.applicationName) 添加食材",
      ],
      shortTitle: "Add Ingredients",
      systemImageName: "carrot.fill"
    )
    AppShortcut(
      intent: FindRecipesIntent(),
      phrases: [
        "Find a recipe with \(.applicationName)",
        "用 \(.applicationName) 找菜谱",
      ],
      shortTitle: "Find Recipes",
      systemImageName: "fork.knife"
    )
    AppShortcut(
      intent: OpenSavedRecipeIntent(),
      phrases: [
        "Open a saved recipe in \(.applicationName)",
        "在 \(.applicationName) 打开收藏菜谱",
      ],
      shortTitle: "Open Saved Recipe",
      systemImageName: "bookmark.fill"
    )
  }
}
