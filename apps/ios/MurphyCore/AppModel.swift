import Foundation
import Observation

public enum SheetDestination: Identifiable, Hashable, Sendable {
  case settings
  case camera
  case ingredientKnowledge(ingredient: Ingredient)
  case nameLearning(recipeID: String)
  case video(recipeID: String)

  public var id: String {
    switch self {
    case .settings: "settings"
    case .camera: "camera"
    case .ingredientKnowledge(let ingredient): "ingredient-knowledge-\(ingredient.id)"
    case .nameLearning: "name-learning"
    case .video: "video"
    }
  }
}

public enum StreamRetryRequest: Hashable, Sendable {
  case recommendation(sessionID: String, force: Bool)
}

@MainActor
@Observable
public final class AppModel {
  private static let recipeDetailCacheVersion = "mastra-v1"
  private static let recipeRecommendationCacheVersion = "mastra-v1"
  private static let welcomeTextZH =
    "嗨，小厨师！告诉我你有哪些食材，我会推荐适合小朋友的营养菜谱。"
  private static let welcomeTextEN =
    "Hi, little chef! Tell me what ingredients you have and I will find a kid-friendly recipe."
  private static let legacyWelcomeTexts: Set<String> = [
    welcomeTextZH,
    welcomeTextEN,
    "嗨，小厨师！把家里的食材告诉我，我们一起想想今天做什么。",
    "Hi, little chef! Tell me what you have, and we'll decide what to cook.",
  ]
  // The detail API deliberately salvages any complete steps from a truncated model response.
  // Keep the iOS acceptance rule aligned with the server and web client so usable details do
  // not become false failures just because the provider returned fewer than the requested five.
  private static let minimumRecipeStepCount = 1

  public var sessions: [ChatSession] = []
  public var activeSessionID = ""
  public var favorites: [FavoriteRecipe] = []
  public var inputText = ""
  public var locale: AppLocale
  public var pronunciationEnabled: Bool
  public var presentedSheet: SheetDestination?
  public var isWorking = false
  public private(set) var isRecommendingRecipes = false
  public var statusMessage = ""
  public var streamingMessageID: String?
  public var streamingSessionID: String?
  public var streamingText = ""
  public var streamingGeneration = 0
  public var retryRequests: [String: StreamRetryRequest] = [:]
  public var errorMessage: String?
  public var seasonalSuggestions: [SeasonalSuggestion] = []
  public var ingredientKnowledge: [String: IngredientKnowledge] = [:]
  public var selectedKnowledgeName: String?
  public var recipeDetails: [String: RecipeDetail] = [:]
  public var recipeDetailStates: [String: MessageDeliveryState] = [:]
  public private(set) var detailProgress: [String: ReplyProgress] = [:]
  public var recipeDetailStreamingText: [String: String] = [:]
  public var recipeVideos: [String: CookingVideo] = [:]
  public var selectedRecipeID: String?
  public private(set) var isBootstrapped = false

  public let api: APIClient
  public var exclusions: [String] = []
  public var filters = ""
  public private(set) var previews: [RecipeSummary] = []
  public func waitForDetail(_ id: String) async { await recipeDetailTasks[id]?.value }
  private let persistence: PersistenceController
  private let imageStore: ImageStore
  private let defaults: UserDefaults
  @ObservationIgnored private var activeTask: Task<Void, Never>?
  @ObservationIgnored private var recipeDetailTasks: [String: Task<Void, Never>] = [:]

  public init(
    api: APIClient,
    persistence: PersistenceController,
    imageStore: ImageStore = .shared,
    defaults: UserDefaults = .standard
  ) {
    self.api = api
    self.persistence = persistence
    self.imageStore = imageStore
    self.defaults = defaults
    locale = AppLocale(rawValue: defaults.string(forKey: "murphy.locale") ?? "zh") ?? .zh
    pronunciationEnabled = defaults.object(forKey: "murphy.pronunciation") as? Bool ?? true
    activeSessionID = defaults.string(forKey: "murphy.active-session") ?? ""
  }

  public var activeSession: ChatSession? {
    sessions.first { $0.id == activeSessionID }
  }

  public var activeIngredients: [Ingredient] { activeSession?.ingredients ?? [] }

  public var isEnglish: Bool { locale == .en }

  public func text(_ zh: String, _ en: String) -> String { isEnglish ? en : zh }

  public func conversationTitle(for session: ChatSession) -> String {
    guard Self.isDefaultConversationTitle(session.title) else { return session.title }
    return text("新对话", "New Conversation")
  }

  public func localizedMessageText(for message: ChatMessage) -> String {
    guard message.role == .assistant, Self.legacyWelcomeTexts.contains(message.text) else {
      return message.text
    }
    return text(Self.welcomeTextZH, Self.welcomeTextEN)
  }

  public func bootstrap(includeSeasonalSuggestions: Bool = true) async {
    do {
      sessions = try persistence.chats.load()
      favorites = try persistence.favorites.load()
    } catch {
      errorMessage = text("本机数据加载失败。", "Local data could not be loaded.")
    }
    if ProcessInfo.processInfo.arguments.contains("-ui-testing-agent-demo") {
      installUITestDemoConversation()
    }
    if sessions.isEmpty {
      createConversation()
    } else if !sessions.contains(where: { $0.id == activeSessionID }) {
      activeSessionID = sessions[0].id
    }
    persistSettings()
    isBootstrapped = true
    await syncIntentFavorites()
    if ProcessInfo.processInfo.arguments.contains("-ui-testing-agent-demo") {
      installUITestSeasonalSuggestions()
    } else if includeSeasonalSuggestions {
      await loadSeasonalSuggestions()
    }
    #if DEBUG
      if let argumentIndex = ProcessInfo.processInfo.arguments.firstIndex(of: "-ui-testing-draft"),
        ProcessInfo.processInfo.arguments.indices.contains(argumentIndex + 1)
      {
        inputText = ProcessInfo.processInfo.arguments[argumentIndex + 1]
      }
    #endif
    await consumeIntentRoutes()
  }

  public func setLocale(_ locale: AppLocale) {
    if locale != self.locale { ingredientKnowledge.removeAll() }
    self.locale = locale
    persistSettings()
  }

  public func setPronunciationEnabled(_ enabled: Bool) {
    pronunciationEnabled = enabled
    persistSettings()
  }

  public func createConversation() {
    let message = ChatMessage(
      role: .assistant,
      text: text(Self.welcomeTextZH, Self.welcomeTextEN)
    )
    let session = ChatSession(
      title: text("新对话", "New Conversation"),
      messages: [message]
    )
    sessions.insert(session, at: 0)
    activeSessionID = session.id
    try? persistence.chats.save(session)
    persistSettings()
  }

  public func selectConversation(id: String) {
    guard sessions.contains(where: { $0.id == id }) else { return }
    activeSessionID = id
    selectedRecipeID = nil
    persistSettings()
  }

  public func deleteConversation(id: String) async {
    let removedImageIDs = Set(
      sessions.first(where: { $0.id == id })?.messages.compactMap(\.imageAssetID) ?? [])
    sessions.removeAll { $0.id == id }
    try? persistence.chats.delete(id: id)
    let retainedImageIDs = Set(sessions.flatMap(\.messages).compactMap(\.imageAssetID))
    await imageStore.delete(ids: removedImageIDs.subtracting(retainedImageIDs))
    if sessions.isEmpty {
      createConversation()
    } else if activeSessionID == id {
      activeSessionID = sessions[0].id
    }
    persistSettings()
  }

  public func submitText() {
    let value = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty, !isWorking else { return }
    inputText = ""
    activeTask?.cancel()
    activeTask = Task { await parseText(value) }
  }

  public func parseText(_ text: String, voice: Bool = false) async {
    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    isWorking = true
    statusMessage = self.text("正在识别食材…", "Recognizing ingredients…")
    errorMessage = nil
    appendMessage(ChatMessage(role: .user, text: text))
    do {
      let parsed = try await api.parseIngredients(text: text, locale: locale, voice: voice)
      try Task.checkCancellation()
      guard !parsed.isEmpty else {
        throw APIError(
          status: 422, code: "EMPTY",
          message: self.text("未识别出食材，请重试。", "No ingredients recognized. Please retry."))
      }
      mergeIngredients(parsed)
      appendMessage(
        ChatMessage(
          role: .assistant,
          text: self.text(
            "我识别到了这些食材，请确认后再推荐菜谱。",
            "I found these ingredients. Check them before asking for recipes."),
          ingredients: activeIngredients
        ))
    } catch is CancellationError {
      return
    } catch {
      errorMessage = localized(error)
    }
    isWorking = false
    statusMessage = ""
  }

  public func selectSeasonalSuggestion(_ suggestion: SeasonalSuggestion) {
    guard !isWorking else { return }
    let ingredient = Ingredient(
      name: suggestion.name,
      normalizedName: suggestion.name,
      quantity: text("适量", "as needed"),
      source: .manual,
      confidence: 1
    )
    mutateActive { session in
      session.ingredients = [ingredient]
      session.updatedAt = .now
    }
    appendMessage(ChatMessage(role: .user, text: suggestion.name))
    appendMessage(
      ChatMessage(
        role: .assistant,
        text: text(
          "已选择时令食材：\(suggestion.name)。你可以继续补充食材，也可以直接搜索菜谱。",
          "Selected seasonal ingredient: \(suggestion.name). You can add more ingredients or ask for recipe ideas now."
        ),
        ingredients: [ingredient]
      ))
  }

  public func recognizeImage(
    data: Data, mimeType: String = "image/jpeg", filename: String = "ingredient.jpg"
  ) async {
    guard !isWorking else { return }
    isWorking = true
    statusMessage = text("正在分析照片…", "Analyzing photo…")
    errorMessage = nil
    var assetID: String?
    do {
      assetID = try await imageStore.save(
        data, preferredExtension: mimeType.contains("png") ? "png" : "jpg")
      appendMessage(
        ChatMessage(
          role: .user,
          text: text("我上传了一张食材图片", "I uploaded an ingredient photo"),
          imageAssetID: assetID
        ))
      let parsed = try await api.recognizeImage(
        data: data, mimeType: mimeType, filename: filename, locale: locale)
      guard !parsed.isEmpty else {
        throw APIError(
          status: 422, code: "EMPTY",
          message: self.text("未识别出食材，请重试。", "No ingredients recognized. Please retry."))
      }
      mergeIngredients(parsed)
      appendMessage(
        ChatMessage(
          role: .assistant,
          text: text(
            "我从图片里识别到了这些食材，请确认一下。", "I found these ingredients in the photo. Please check them."),
          ingredients: activeIngredients
        ))
    } catch {
      errorMessage = localized(error)
    }
    isWorking = false
    statusMessage = ""
  }

  public func removeIngredient(id: String) {
    mutateActive { session in
      session.ingredients.removeAll { $0.id == id }
      session.updatedAt = .now
    }
  }

  public func loadKnowledge(for ingredient: Ingredient, force: Bool = false) async {
    let key = "mastra-v1:\(locale.rawValue):\(ingredient.normalizedName ?? ingredient.name)"
    selectedKnowledgeName = ingredient.name
    if !force,
      let cached: IngredientKnowledge = try? persistence.cache.value(
        for: key, kind: "knowledge", as: IngredientKnowledge.self)
    {
      ingredientKnowledge[ingredient.name] = cached
      return
    }
    do {
      let value = try await api.ingredientKnowledge(
        name: ingredient.name, locale: locale, pinyinMode: pronunciationEnabled)
      ingredientKnowledge[ingredient.name] = value
      try? persistence.cache.set(value, for: key, kind: "knowledge")
    } catch {
      errorMessage = localized(error)
    }
  }

  public func recommendRecipes(force: Bool = false) {
    guard !activeIngredients.isEmpty else {
      errorMessage = text("请先添加食材。", "Add ingredients first.")
      return
    }
    guard activeIngredients.count <= 10 else {
      errorMessage = text("一次最多支持 10 个食材。", "Up to 10 ingredients are supported.")
      return
    }
    guard !isRecommendingRecipes else { return }
    activeTask?.cancel()
    previews = []
    isRecommendingRecipes = true
    let sessionID = activeSessionID
    activeTask = Task {
      defer { isRecommendingRecipes = false }
      await runRecommendation(sessionID: sessionID, force: force)
    }
  }

  public func cancelCurrentWork() {
    activeTask?.cancel()
    activeTask = nil
    if let messageID = streamingMessageID, let sessionID = streamingSessionID {
      finalizeStreamingMessage(
        messageID: messageID,
        sessionID: sessionID,
        state: .cancelled,
        fallback: text("已停止生成。", "Generation stopped.")
      )
    }
    isWorking = false
    isRecommendingRecipes = false
    statusMessage = ""
  }

  public func loadDetail(
    for recipe: RecipeSummary, force: Bool = false, sourceSessionID: String? = nil
  ) {
    guard recipeDetailStates[recipe.id] != .streaming else { return }
    if !force, let existing = recipeDetails[recipe.id],
      existing.steps.count >= Self.minimumRecipeStepCount
    {
      recipeDetailStates[recipe.id] = .complete
      return
    }
    recipeDetails[recipe.id] = nil
    recipeDetailStates[recipe.id] = .streaming
    recipeDetailStreamingText[recipe.id] = ""
    recipeDetailTasks[recipe.id]?.cancel()
    detailProgress[recipe.id] = ReplyProgress()
    let sessionID = sessions.first(where: { $0.id == sourceSessionID })?.id ?? activeSessionID
    recipeDetailTasks[recipe.id] = Task {
      await runDetail(sessionID: sessionID, recipe: recipe, force: force)
    }
  }

  public func cancelDetailGeneration(recipeID: String) {
    recipeDetailTasks[recipeID]?.cancel()
    detailProgress[recipeID] = nil
    recipeDetailTasks[recipeID] = nil
    if recipeDetailStates[recipeID] == .streaming {
      recipeDetailStates[recipeID] = .cancelled
    }
  }

  public func retryStream(messageID: String) {
    guard !isWorking, let request = retryRequests[messageID] else { return }
    activeTask?.cancel()
    switch request {
    case .recommendation(let sessionID, let force):
      activeTask = Task {
        await runRecommendation(
          sessionID: sessionID,
          force: force,
          retryingMessageID: messageID
        )
      }
    }
  }

  public func toggleFavorite(_ recipe: RecipeSummary) async {
    do {
      favorites = try persistence.favorites.toggle(recipe: recipe, sessionID: activeSessionID)
      await syncIntentFavorites()
    } catch {
      errorMessage = localized(error)
    }
  }

  public func isFavorite(_ recipeID: String) -> Bool { favorites.contains { $0.id == recipeID } }

  public func openFavorite(_ favorite: FavoriteRecipe) {
    if let sessionID = favorite.sessionID, sessions.contains(where: { $0.id == sessionID }) {
      selectConversation(id: sessionID)
    } else {
      appendMessage(
        ChatMessage(
          role: .assistant,
          text: text("这是你收藏的菜谱。", "Here is your saved recipe."),
          recipes: [favorite.recipe]
        ))
    }
    selectedRecipeID = favorite.id
  }

  public func loadVideo(for recipe: RecipeSummary) async {
    guard hasConfiguredVideo(for: recipe) else { return }
    if recipeVideos[recipe.id] != nil {
      presentedSheet = .video(recipeID: recipe.id)
      return
    }
    do {
      if let video = try await api.matchVideo(recipeName: recipe.name) {
        recipeVideos[recipe.id] = video
        presentedSheet = .video(recipeID: recipe.id)
      } else {
        errorMessage = text("暂未匹配到已审核视频。", "No approved video is available yet.")
      }
    } catch {
      errorMessage = localized(error)
    }
  }

  public func hasConfiguredVideo(for recipe: RecipeSummary) -> Bool {
    let normalized = recipe.name
      .components(separatedBy: .whitespacesAndNewlines)
      .joined()
    return normalized == "番茄炒蛋" || normalized == "凉拌手撕鸡"
  }

  public func consumeIntentRoutes() async {
    for route in await IntentHandoffStore.shared.consumeRoutes() {
      switch route {
      case .addIngredients(let ingredients):
        mergeIngredients(ingredients)
        appendMessage(
          ChatMessage(
            role: .assistant,
            text: text("已从快捷指令加入食材。", "Ingredients were added from Shortcuts."),
            ingredients: activeIngredients
          ))
      case .findRecipes(let query, let routeLocale):
        setLocale(routeLocale)
        inputText = query
        await parseText(query)
      case .openRecipe(let id):
        if let favorite = favorites.first(where: { $0.id == id }) { openFavorite(favorite) }
      }
    }
  }

  private func runRecommendation(
    sessionID: String,
    force: Bool,
    retryingMessageID: String? = nil
  ) async {
    guard let session = sessions.first(where: { $0.id == sessionID }) else { return }
    let ingredients = session.ingredients
    let key = recommendationCacheKey(ingredients)
    #if DEBUG
      if ProcessInfo.processInfo.arguments.contains("-ui-testing-slow-recommendation") {
        do {
          try await Task.sleep(for: .seconds(1.5))
        } catch {
          return
        }
      }
    #endif
    if retryingMessageID == nil, !force,
      let cached: RecommendationResponse = try? persistence.cache.value(
        for: key, kind: "recommendation", as: RecommendationResponse.self)
    {
      appendMessage(
        ChatMessage(
          role: .assistant,
          text: RecipeMarkdownComposer.recommendation(cached, locale: locale),
          ingredients: ingredients,
          recipes: cached.recipes
        ),
        to: sessionID
      )
      for detail in cached.recipeDetails ?? [] { recipeDetails[detail.id] = detail }
      return
    }

    let request = StreamRetryRequest.recommendation(sessionID: sessionID, force: true)
    let messageID = beginStreamingMessage(
      sessionID: sessionID,
      retryingMessageID: retryingMessageID,
      ingredients: ingredients,
      recipes: [],
      request: request
    )
    errorMessage = nil
    var streamedText = ""
    var response: RecommendationResponse?
    var lastPublishedAt = Date.distantPast
    do {
      let events = try await api.recommendationStream(
        ingredients: ingredients,
        userPrompt: text(
          "请基于确认后的食材推荐儿童菜谱。", "Recommend kid-friendly recipes using the confirmed ingredients.")
          + " " + filters,
        childContext: session.childContext,
        locale: locale,
        pinyinMode: pronunciationEnabled, allergens: exclusions
      )
      for try await event in events {
        try Task.checkCancellation()
        if let delta = event.delta {
          streamedText += delta
          if Date().timeIntervalSince(lastPublishedAt) >= 0.05 {
            publishStreamingText(streamedText, messageID: messageID)
            lastPublishedAt = .now
          }
        }
        if event.type == "error" {
          throw APIError(status: 0, code: "STREAM_ERROR", message: event.message ?? "Stream failed")
        }
        if event.cardType == "recipe-card", let data = event.props?.data {
          response = try data.decode(RecommendationResponse.self)
          previews = response?.recipes ?? []
        }
      }
      guard let finalResponse = response, !finalResponse.recipes.isEmpty else {
        throw URLError(.cannotParseResponse)
      }
      let markdown =
        streamedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ? RecipeMarkdownComposer.recommendation(finalResponse, locale: locale)
        : streamedText
      publishStreamingText(markdown, messageID: messageID)
      finishStreamingMessage(
        messageID: messageID,
        sessionID: sessionID,
        text: markdown,
        recipes: finalResponse.recipes,
        state: .complete
      )
      if let response {
        for detail in response.recipeDetails ?? [] { recipeDetails[detail.id] = detail }
        try? persistence.cache.set(response, for: key, kind: "recommendation")
      }
    } catch is CancellationError {
      finalizeStreamingMessage(
        messageID: messageID,
        sessionID: sessionID,
        state: .cancelled,
        fallback: text("已停止生成。", "Generation stopped.")
      )
      return
    } catch {
      errorMessage = localized(error)
      finalizeStreamingMessage(
        messageID: messageID,
        sessionID: sessionID,
        state: .failed,
        fallback: text("菜谱生成失败，可以重试。", "Recipe generation failed. You can retry.")
      )
    }
  }

  private func runDetail(
    sessionID: String,
    recipe: RecipeSummary,
    force: Bool
  ) async {
    guard !Task.isCancelled, let session = sessions.first(where: { $0.id == sessionID }) else { return }
    let cacheKey = recipeDetailCacheKey(recipe, ingredients: session.ingredients)
    if !force,
      let cached: RecipeDetail = try? persistence.cache.value(
        for: cacheKey, kind: "detail", as: RecipeDetail.self),
      cached.steps.count >= Self.minimumRecipeStepCount
    {
      recipeDetails[recipe.id] = cached
      recipeDetailStates[recipe.id] = .complete
      recipeDetailStreamingText[recipe.id] = nil
      detailProgress[recipe.id] = nil
      recipeDetailTasks[recipe.id] = nil
      return
    }

    recipeDetailStates[recipe.id] = .streaming
    recipeDetailStreamingText[recipe.id] = ""
    var streamedText = ""
    var detail: RecipeDetail?
    var lastPublishedAt = Date.distantPast
    do {
      #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing-slow-detail") {
          try await Task.sleep(for: .seconds(1.5))
        }
      #endif
      let events = try await api.detailStream(
        recipe: recipe,
        ingredients: session.ingredients,
        childContext: session.childContext,
        locale: locale,
        pinyinMode: pronunciationEnabled, allergens: exclusions
      )
      for try await event in events {
        try Task.checkCancellation()
        if event.type == "status" { detailProgress[recipe.id]?.record(event) }
        if let delta = event.delta {
          streamedText += delta
          if Date().timeIntervalSince(lastPublishedAt) >= 0.05 {
            recipeDetailStreamingText[recipe.id] = streamedText
            lastPublishedAt = .now
          }
        }
        if event.type == "error" {
          throw APIError(status: 0, code: "STREAM_ERROR", message: event.message ?? "Stream failed")
        }
        if event.cardType == "recipe-detail", let data = event.props?.data {
          let decoded = try data.decode(RecipeDetail.self)
          guard decoded.steps.count >= Self.minimumRecipeStepCount else {
            throw APIError(
              status: 0,
              code: "INCOMPLETE_RECIPE_DETAIL",
              message: text(
                "未收到有效的烹饪步骤，请重试。",
                "The recipe did not return any valid cooking steps. Please retry."
              )
            )
          }
          detail = decoded
        }
      }
      try Task.checkCancellation()
      if detail == nil { throw URLError(.cannotParseResponse) }
      if let detail {
        recipeDetails[recipe.id] = detail
        try? persistence.cache.set(detail, for: cacheKey, kind: "detail")
      }
      let markdown =
        streamedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ? detail.map { RecipeMarkdownComposer.detail($0, locale: locale) }
          ?? RecipeMarkdownComposer.summary(recipe, locale: locale)
        : streamedText
      recipeDetailStreamingText[recipe.id] = markdown
      recipeDetailStates[recipe.id] = .complete
      detailProgress[recipe.id] = nil
      recipeDetailTasks[recipe.id] = nil
    } catch is CancellationError {
      guard !Task.isCancelled else { return }
      recipeDetailStates[recipe.id] = .cancelled
      detailProgress[recipe.id] = nil
      recipeDetailTasks[recipe.id] = nil
      return
    } catch {
      guard !Task.isCancelled else { return }
      recipeDetailStates[recipe.id] = .failed
      detailProgress[recipe.id] = nil
      recipeDetailTasks[recipe.id] = nil
    }
  }

  func loadSeasonalSuggestions() async {
    let month = Calendar.current.component(.month, from: .now)
    let fallback = fallbackSeasonalSuggestions(month: month)
    seasonalSuggestions = fallback
    do {
      let suggestions = try await api.seasonalSuggestions(
        month: month,
        childContext: activeSession?.childContext ?? ""
      )
      if !suggestions.isEmpty {
        seasonalSuggestions = suggestions
      }
    } catch {
      seasonalSuggestions = fallback
    }
  }

  private func fallbackSeasonalSuggestions(month: Int) -> [SeasonalSuggestion] {
    switch month {
    case 3...5:
      return [
        SeasonalSuggestion(name: "菠菜", reason: text("清新爽口", "Fresh and light")),
        SeasonalSuggestion(name: "春笋", reason: text("适合春天", "Great for spring")),
        SeasonalSuggestion(name: "草莓", reason: text("口感清甜", "Naturally sweet")),
      ]
    case 6...8:
      return [
        SeasonalSuggestion(name: "黄瓜", reason: text("清爽补水", "Cool and hydrating")),
        SeasonalSuggestion(name: "玉米", reason: text("香甜好做", "Sweet and easy")),
        SeasonalSuggestion(name: "西瓜", reason: text("夏天解暑", "Great for summer")),
      ]
    case 9...11:
      return [
        SeasonalSuggestion(name: "南瓜", reason: text("香甜好做", "Sweet and easy")),
        SeasonalSuggestion(name: "莲藕", reason: text("秋天适合", "Great for autumn")),
        SeasonalSuggestion(name: "苹果", reason: text("润燥温和", "Gentle and soothing")),
      ]
    default:
      return [
        SeasonalSuggestion(name: "白萝卜", reason: text("清淡暖胃", "Light and warming")),
        SeasonalSuggestion(name: "山药", reason: text("温和易做", "Mild and easy")),
        SeasonalSuggestion(name: "橙子", reason: text("冬天适合", "Great for winter")),
      ]
    }
  }

  public func mergeIngredients(_ values: [Ingredient]) {
    mutateActive { session in
      var merged = session.ingredients
      for value in values {
        let normalized = value.normalizedName ?? value.name
        if !merged.contains(where: {
          ($0.normalizedName ?? $0.name).localizedCaseInsensitiveCompare(normalized) == .orderedSame
        }) {
          guard merged.count < 10 else { break }
          merged.append(value)
        }
      }
      session.ingredients = merged
      session.updatedAt = .now
    }
  }

  private func appendMessage(_ message: ChatMessage, to sessionID: String? = nil) {
    let targetSessionID = sessionID ?? activeSessionID
    mutateSession(id: targetSessionID) { session in
      session.messages.append(message)
      session.messages = Array(session.messages.suffix(40))
      if Self.isDefaultConversationTitle(session.title), message.role == .user {
        session.title = String(message.text.prefix(24))
      }
      session.updatedAt = .now
    }
  }

  private func mutateActive(_ mutation: (inout ChatSession) -> Void) {
    mutateSession(id: activeSessionID, mutation)
  }

  private func mutateSession(id: String, _ mutation: (inout ChatSession) -> Void) {
    guard let index = sessions.firstIndex(where: { $0.id == id }) else { return }
    mutation(&sessions[index])
    let session = sessions[index]
    try? persistence.chats.save(session)
    sessions.sort { $0.updatedAt > $1.updatedAt }
  }

  private func beginStreamingMessage(
    sessionID: String,
    retryingMessageID: String?,
    ingredients: [Ingredient],
    recipes: [RecipeSummary],
    request: StreamRetryRequest
  ) -> String {
    let messageID = retryingMessageID ?? "message_\(UUID().uuidString)"
    if retryingMessageID == nil {
      appendMessage(
        ChatMessage(
          id: messageID,
          role: .assistant,
          text: "",
          ingredients: ingredients,
          recipes: recipes,
          deliveryState: .streaming
        ),
        to: sessionID
      )
    } else {
      mutateSession(id: sessionID) { session in
        guard let index = session.messages.firstIndex(where: { $0.id == messageID }) else { return }
        session.messages[index].text = ""
        session.messages[index].ingredients = ingredients
        session.messages[index].recipes = recipes
        session.messages[index].deliveryState = .streaming
        session.updatedAt = .now
      }
    }
    retryRequests[messageID] = request
    streamingMessageID = messageID
    streamingSessionID = sessionID
    streamingText = ""
    streamingGeneration += 1
    statusMessage = ""
    isWorking = true
    return messageID
  }

  private func publishStreamingText(_ text: String, messageID: String) {
    guard streamingMessageID == messageID else { return }
    streamingText = text
  }

  private func finishStreamingMessage(
    messageID: String,
    sessionID: String,
    text: String,
    recipes: [RecipeSummary],
    state: MessageDeliveryState
  ) {
    guard streamingMessageID == messageID else { return }
    mutateSession(id: sessionID) { session in
      guard let index = session.messages.firstIndex(where: { $0.id == messageID }) else { return }
      session.messages[index].text = text
      session.messages[index].recipes = recipes
      session.messages[index].deliveryState = state
      session.updatedAt = .now
    }
    if state == .complete { retryRequests[messageID] = nil }
    streamingMessageID = nil
    streamingSessionID = nil
    streamingText = ""
    statusMessage = ""
    isWorking = false
    activeTask = nil
  }

  private func finalizeStreamingMessage(
    messageID: String,
    sessionID: String,
    state: MessageDeliveryState,
    fallback: String
  ) {
    guard streamingMessageID == messageID else { return }
    let finalText =
      streamingText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      ? fallback
      : streamingText
    let recipes =
      sessions.first(where: { $0.id == sessionID })?.messages
      .first(where: { $0.id == messageID })?.recipes ?? []
    finishStreamingMessage(
      messageID: messageID,
      sessionID: sessionID,
      text: finalText,
      recipes: recipes,
      state: state
    )
  }

  func recommendationCacheKey(_ ingredients: [Ingredient]) -> String {
    Self.recipeRecommendationCacheVersion + ":"
      + ingredients.map { ($0.normalizedName ?? $0.name).lowercased() }.sorted().joined(
        separator: "|")
      + ":\(locale.rawValue):\(pronunciationEnabled):\(exclusions.sorted()):\(filters)"
  }

  func recipeDetailCacheKey(_ recipe: RecipeSummary, ingredients: [Ingredient]) -> String {
    let ingredientKey =
      ingredients
      .map { ($0.normalizedName ?? $0.name).lowercased() }
      .sorted()
      .joined(separator: "|")
    let recipeName = recipe.name
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
    return
      "\(Self.recipeDetailCacheVersion):\(recipeName):\(recipe.id):\(exclusions.sorted()):\(ingredientKey):\(locale.rawValue):\(pronunciationEnabled)"
  }

  private func localized(_ error: Error) -> String {
    if isEnglish { return "The request failed. Please try again." }
    return (error as? LocalizedError)?.errorDescription ?? "请求失败，请稍后重试。"
  }

  private static func isDefaultConversationTitle(_ title: String) -> Bool {
    title == "新对话" || title == "New Conversation"
  }

  private func persistSettings() {
    defaults.set(locale.rawValue, forKey: "murphy.locale")
    defaults.set(pronunciationEnabled, forKey: "murphy.pronunciation")
    defaults.set(activeSessionID, forKey: "murphy.active-session")
  }

  private func installUITestDemoConversation() {
    let recipe = RecipeSummary(
      id: "ui-demo-recipe",
      name: "番茄炒蛋",
      namePinyin: "fān qié chǎo dàn",
      englishName: "Tomato Scrambled Eggs",
      ageRange: "8–12岁",
      difficulty: "medium",
      estimatedTimeMinutes: 20,
      fitReasons: ["酸甜开胃", "蛋白质丰富"],
      riskAlerts: ["热锅和翻炒环节请由家长操作"],
      nutritionSummary: "番茄提供维生素，鸡蛋补充优质蛋白质。",
      ingredients: [
        RecipeIngredient(name: "番茄", quantity: "2个"),
        RecipeIngredient(name: "鸡蛋", quantity: "2个"),
        RecipeIngredient(name: "食用油", quantity: "1汤匙"),
      ],
      canCookWithCurrentIngredients: true
    )
    let recipeWithoutVideo = RecipeSummary(
      id: "ui-demo-no-video-recipe",
      name: "青菜炒蛋",
      namePinyin: nil,
      englishName: "Stir-fried Greens and Eggs",
      ageRange: "10–14岁",
      difficulty: "hard",
      estimatedTimeMinutes: 18,
      nutritionSummary: "青菜搭配鸡蛋，颜色清爽、口感柔和。",
      ingredients: [
        RecipeIngredient(name: "青菜", quantity: "1把"),
        RecipeIngredient(name: "鸡蛋", quantity: "1个"),
        RecipeIngredient(name: "番茄", quantity: "1个"),
      ],
      canCookWithCurrentIngredients: true
    )
    let ingredients = [
      Ingredient(id: "ui-tomato", name: "番茄", quantity: "2个"),
      Ingredient(id: "ui-egg", name: "鸡蛋", quantity: "2个"),
      Ingredient(id: "ui-greens", name: "青菜", quantity: "1把"),
    ]
    let messages = [
      ChatMessage(
        id: "ui-welcome",
        role: .assistant,
        text: text(
          "嗨，小厨师！把家里的食材告诉我，我们一起想想今天做什么。",
          "Hi, little chef! Tell me what you have, and we'll decide what to cook."
        )
      ),
      ChatMessage(
        id: "ui-user-ingredients",
        role: .user,
        text: text("我有番茄、鸡蛋和青菜", "I have tomatoes, eggs, and greens")
      ),
      ChatMessage(
        id: "ui-confirm-ingredients",
        role: .assistant,
        text: "",
        ingredients: ingredients
      ),
      ChatMessage(
        id: "ui-recipe",
        role: .assistant,
        text: RecipeMarkdownComposer.summary(recipe, locale: locale),
        ingredients: ingredients,
        recipes: [recipe, recipeWithoutVideo]
      ),
    ]
    let session = ChatSession(
      id: "ui-demo-session",
      title: text("番茄炒蛋", "Tomato Scrambled Eggs"),
      ingredients: ingredients,
      messages: messages
    )
    sessions = [session]
    activeSessionID = session.id
    ingredientKnowledge["番茄"] = IngredientKnowledge(
      name: "番茄",
      nutritionValues: ["含有维生素 C", "番茄红素帮助补充抗氧化营养"],
      origin: "中国多地温暖地区均有种植",
      growingClimate: "喜欢光照充足、温暖且排水良好的环境",
      seasonalAvailability: "夏秋是主要产期，芒种至白露前后常见",
      bestPairings: ["鸡蛋", "牛肉", "土豆"],
      kidFact: "番茄熟了会由青色慢慢变红。",
      safetyNote: "食用前用流动水洗净，切配时请家长协助。"
    )
    recipeDetails[recipe.id] = RecipeDetail(
      id: recipe.id,
      name: recipe.name,
      namePinyin: recipe.namePinyin,
      prepTimeMinutes: 5,
      cookTimeMinutes: 10,
      ingredients: [
        RecipeIngredient(name: "番茄", quantity: "2个"),
        RecipeIngredient(name: "鸡蛋", quantity: "2个"),
      ],
      steps: [
        CookingStep(
          id: "ui-step-prepare",
          title: "洗切番茄",
          description: "把番茄洗净，切配请家长协助。",
          tip: "切成小块更容易炒软。",
          riskLevel: "medium",
          requiresParentAssist: true,
          childAction: "清洗番茄",
          parentAction: "使用刀具切番茄"
        ),
        CookingStep(
          id: "ui-step-cook",
          title: "炒熟食材",
          description: "先炒鸡蛋，再加入番茄翻炒。",
          tip: "小火更安全。",
          riskLevel: "high",
          requiresParentAssist: true,
          childAction: "在安全距离观察变化",
          parentAction: "负责开火和翻炒"
        ),
        CookingStep(
          id: "ui-step-egg",
          title: "炒好鸡蛋",
          description: "鸡蛋液入锅后轻轻推散，凝固后先盛出。",
          tip: "鸡蛋刚凝固时口感更嫩。",
          riskLevel: "high",
          requiresParentAssist: true,
          childAction: "观察鸡蛋从液体变成金黄色小块",
          parentAction: "负责开火、翻炒和盛出鸡蛋"
        ),
        CookingStep(
          id: "ui-step-tomato",
          title: "炒出番茄汁",
          description: "把番茄倒入锅中翻炒，看到番茄变软并出现汤汁。",
          tip: "用中小火慢慢炒，番茄汁会更浓。",
          riskLevel: "high",
          requiresParentAssist: true,
          childAction: "观察番茄颜色和软硬变化",
          parentAction: "负责热锅和翻炒番茄"
        ),
        CookingStep(
          id: "ui-step-finish",
          title: "合炒并装盘",
          description: "鸡蛋倒回锅中和番茄拌匀，关火后装盘。",
          tip: "鸡蛋均匀裹上番茄汁就完成了。",
          riskLevel: "medium",
          requiresParentAssist: true,
          childAction: "在餐桌上摆好隔热垫",
          parentAction: "负责合炒、关火和端盘"
        ),
      ]
    )
    recipeDetailStates[recipe.id] = .complete
    recipeVideos[recipe.id] = CookingVideo(
      id: "ui-demo-tomato-video",
      recipeName: recipe.name,
      recipeAliases: [recipe.name],
      ingredients: ["番茄", "鸡蛋"],
      videoURL:
        "https://lilicoconut.me/videos/murphy_cookbbok_fried_egg_with_tomatoes.mp4",
      coverURL: "",
      durationSeconds: 12,
      resolution: "720p"
    )
    try? persistence.chats.save(session)
  }

  private func installUITestSeasonalSuggestions() {
    seasonalSuggestions = [
      SeasonalSuggestion(name: "南瓜", reason: "香甜好做"),
      SeasonalSuggestion(name: "莲藕", reason: "秋天适合"),
      SeasonalSuggestion(name: "番茄", reason: "酸甜好搭配"),
    ]
  }

  private func syncIntentFavorites() async {
    await IntentHandoffStore.shared.updateFavorites(favorites)
  }
}
