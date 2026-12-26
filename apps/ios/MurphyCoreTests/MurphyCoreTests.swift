import MurphyIntents
import SwiftData
import XCTest

@testable import MurphyCore

private final class StubURLProtocol: URLProtocol, @unchecked Sendable {
  nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    guard let handler = Self.handler else {
      client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
      return
    }
    do {
      let (response, data) = try handler(request)
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: data)
      client?.urlProtocolDidFinishLoading(self)
    } catch {
      client?.urlProtocol(self, didFailWithError: error)
    }
  }

  override func stopLoading() {}
}

private func bodyData(from request: URLRequest) -> Data? {
  if let body = request.httpBody { return body }
  guard let stream = request.httpBodyStream else { return nil }

  stream.open()
  defer { stream.close() }
  var data = Data()
  var buffer = [UInt8](repeating: 0, count: 4_096)
  while stream.hasBytesAvailable {
    let count = stream.read(&buffer, maxLength: buffer.count)
    if count < 0 { return nil }
    if count == 0 { break }
    data.append(buffer, count: count)
  }
  return data
}

private final class LockedCounter: @unchecked Sendable {
  private let lock = NSLock()
  private var storage = 0

  func increment() -> Int {
    lock.lock()
    defer { lock.unlock() }
    storage += 1
    return storage
  }

  var value: Int {
    lock.lock()
    defer { lock.unlock() }
    return storage
  }
}

final class MurphyCoreTests: XCTestCase {
  override func tearDown() {
    StubURLProtocol.handler = nil
    super.tearDown()
  }

  private func makeClient() -> APIClient {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubURLProtocol.self]
    return APIClient(
      baseURL: URL(string: "https://example.test/api/v1")!,
      session: URLSession(configuration: configuration))
  }

  func testSpeechSendsLocaleAndReadsMP3() async throws {
    let client = makeClient()
    for locale in [AppLocale.zh, .en] {
      let text = locale == .zh ? "洗净并擦干浆果。" : "Wash and dry the berries."
      StubURLProtocol.handler = { request in
        XCTAssertEqual(request.url?.path, "/api/v1/chat/speech")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNotNil(request.value(forHTTPHeaderField: "X-Murphy-Device"))
        let body = try JSONDecoder().decode([String: String].self, from: XCTUnwrap(bodyData(from: request)))
        XCTAssertEqual(body, ["text": text, "locale": locale.rawValue])
        return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
          headerFields: ["Content-Type": "audio/mpeg"])!, Data([1, 2, 3]))
      }
      let audio = try await client.speech(text: text, locale: locale)
      XCTAssertEqual(audio, Data([1, 2, 3]))
    }
  }

  func testSSEParserHandlesSplitPackets() throws {
    var parser = SSEParser()
    let first = try parser.append(Data("data: {\"type\":\"text-delta\",\"id\":\"1\",\"del".utf8))
    XCTAssertTrue(first.isEmpty)

    let second = try parser.append(Data("ta\":\"你好\"}\n\ndata: {\"type\":\"finish\"}\n\n".utf8))
    XCTAssertEqual(second.count, 2)
    XCTAssertEqual(second.first?.delta, "你好")
    XCTAssertEqual(second.last?.type, "finish")
  }

  func testRecommendationPayloadDecodesFromStreamCardData() throws {
    let json = """
      {
        "recipes": [{
          "id": "recipe_1",
          "name": "番茄炒蛋",
          "englishName": "Tomato Eggs",
          "estimatedTimeMinutes": 20,
          "riskAlerts": ["热锅需要家长协助"]
        }],
        "sortBy": "balanced"
      }
      """
    let response = try JSONDecoder().decode(RecommendationResponse.self, from: Data(json.utf8))
    XCTAssertEqual(response.recipes.first?.name, "番茄炒蛋")
    XCTAssertEqual(response.recipes.first?.estimatedTimeMinutes, 20)
  }

  func testLegacyChatMessageDefaultsToCompleteDelivery() throws {
    let data = Data(
      #"{"id":"legacy","role":"assistant","text":"你好","createdAt":0,"ingredients":[],"recipes":[]}"#
        .utf8)
    let message = try JSONDecoder().decode(ChatMessage.self, from: data)
    XCTAssertNil(message.deliveryState)
    XCTAssertEqual(message.effectiveDeliveryState, .complete)
  }

  func testAPIErrorEnvelopeMapsStatusCodeAndMessage() async throws {
    StubURLProtocol.handler = { request in
      XCTAssertEqual(request.url?.path, "/api/v1/ingredients/parse-text")
      let response = HTTPURLResponse(
        url: request.url!, statusCode: 422, httpVersion: nil, headerFields: nil)!
      let body = Data(#"{"error":{"code":"INVALID_INPUT","message":"请输入食材"}}"#.utf8)
      return (response, body)
    }

    do {
      _ = try await makeClient().parseIngredients(text: "")
      XCTFail("Expected APIError")
    } catch let error as APIError {
      XCTAssertEqual(error.status, 422)
      XCTAssertEqual(error.code, "INVALID_INPUT")
      XCTAssertEqual(error.message, "请输入食材")
    }
  }

  func testConnectionFailureMapsToAgentServiceError() async throws {
    StubURLProtocol.handler = { _ in throw URLError(.cannotConnectToHost) }

    do {
      _ = try await makeClient().parseIngredients(text: "番茄")
      XCTFail("Expected APIError")
    } catch let error as APIError {
      XCTAssertEqual(error.code, "NETWORK_UNAVAILABLE")
      XCTAssertTrue(error.message.contains("无法连接智能体服务"))
    }
  }

  @MainActor
  func testSeasonalSuggestionsFallBackToLocalValuesWhenAPIIsUnavailable() async throws {
    StubURLProtocol.handler = { _ in throw URLError(.cannotConnectToHost) }

    let persistence = try PersistenceController(inMemory: true)
    let model = AppModel(api: makeClient(), persistence: persistence)

    await model.loadSeasonalSuggestions()

    XCTAssertEqual(model.seasonalSuggestions.count, 3)
    XCTAssertTrue(model.seasonalSuggestions.allSatisfy { !$0.name.isEmpty && !$0.reason.isEmpty })
  }

  func testVideoMatchUsesRecipeNameAndDecodesInterfaceVideoURL() async throws {
    StubURLProtocol.handler = { request in
      XCTAssertEqual(request.httpMethod, "POST")
      XCTAssertEqual(request.url?.path, "/api/v1/recipe-videos/match")
      let body = try XCTUnwrap(bodyData(from: request))
      let payload = try JSONSerialization.jsonObject(with: body) as? [String: String]
      XCTAssertEqual(payload?["recipeName"], "凉拌手撕鸡")

      let response = HTTPURLResponse(
        url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
      let data = Data(
        #"{"data":{"video":{"id":"chicken-video","recipeName":"凉拌手撕鸡","recipeAliases":["凉拌手撕鸡"],"ingredients":["鸡肉"],"videoUrl":"https://lilicoconut.me/videos/murphy_cookbook_hand_shredded_chicken.mp4","coverUrl":"https://lilicoconut.me/images/murphy_cookbook_hand_shredded_chicken_cover.jpg","durationSeconds":12,"resolution":"720p"}}}"#
          .utf8)
      return (response, data)
    }

    let video = try await makeClient().matchVideo(recipeName: "凉拌手撕鸡")

    XCTAssertEqual(video?.recipeName, "凉拌手撕鸡")
    XCTAssertEqual(
      video?.videoURL,
      "https://lilicoconut.me/videos/murphy_cookbook_hand_shredded_chicken.mp4"
    )
  }

  func testMultipartImageRequestContainsFileAndBoundary() async throws {
    StubURLProtocol.handler = { request in
      let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
      XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary=MurphyBoundary-"))
      let body = try XCTUnwrap(bodyData(from: request))
      let bodyText = String(decoding: body, as: UTF8.self)
      XCTAssertTrue(bodyText.contains("filename=\"lunch.jpg\""))
      XCTAssertTrue(bodyText.contains("Content-Type: image/jpeg"))
      let response = HTTPURLResponse(
        url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
      return (
        response,
        Data(
          #"{"data":{"ingredients":[{"id":"i1","name":"番茄","quantity":"2个","source":"image"}]}}"#
            .utf8)
      )
    }

    let ingredients = try await makeClient().recognizeImage(
      data: Data("jpeg-fixture".utf8),
      mimeType: "image/jpeg",
      filename: "lunch.jpg"
    )
    XCTAssertEqual(ingredients.map(\.name), ["番茄"])
  }

  func testUploadLargerThanTenMegabytesIsRejectedBeforeNetworking() async {
    XCTAssertEqual(APIClient.maximumUploadBytes, 10 * 1_024 * 1_024)
    let tooLarge = Data(count: APIClient.maximumUploadBytes + 1)
    do {
      _ = try await makeClient().recognizeImage(
        data: tooLarge, mimeType: "image/jpeg", filename: "large.jpg")
      XCTFail("Expected size validation")
    } catch let error as APIError {
      XCTAssertEqual(error.code, "IMAGE_TOO_LARGE")
    } catch {
      XCTFail("Unexpected error: \(error)")
    }
  }

  @MainActor
  func testChatRepositoryKeepsThirtyNewestSessionsAndFortyMessages() throws {
    let persistence = try PersistenceController(inMemory: true)
    for index in 0..<32 {
      let messages = (0..<45).map { ChatMessage(role: .user, text: "\($0)") }
      let session = ChatSession(
        id: "session_\(index)",
        title: "Session \(index)",
        updatedAt: Date(timeIntervalSince1970: TimeInterval(index)),
        messages: messages
      )
      try persistence.chats.save(session)
    }
    let sessions = try persistence.chats.load()
    XCTAssertEqual(sessions.count, 30)
    XCTAssertEqual(sessions.first?.id, "session_31")
    XCTAssertEqual(sessions.first?.messages.count, 40)
  }

  @MainActor
  func testFavoriteRepositoryTogglesRecipe() throws {
    let persistence = try PersistenceController(inMemory: true)
    let recipe = RecipeSummary(id: "recipe_1", name: "番茄炒蛋")
    var favorites = try persistence.favorites.toggle(recipe: recipe, sessionID: "session_1")
    XCTAssertEqual(favorites.map(\.id), ["recipe_1"])
    favorites = try persistence.favorites.toggle(recipe: recipe, sessionID: "session_1")
    XCTAssertTrue(favorites.isEmpty)
  }

  @MainActor
  func testExpiredCacheIsNotReturned() throws {
    let persistence = try PersistenceController(inMemory: true)
    try persistence.cache.set("value", for: "key", kind: "test")
    try persistence.cache.removeExpired(now: .distantFuture)
    let value: String? = try persistence.cache.value(for: "key", kind: "test", as: String.self)
    XCTAssertNil(value)
  }

  @MainActor
  func testOpeningFavoriteSwitchesSessionAndSelectsRecipe() throws {
    let persistence = try PersistenceController(inMemory: true)
    let defaults = UserDefaults(suiteName: "MurphyCoreTests.\(UUID().uuidString)")!
    let model = AppModel(
      api: APIClient(baseURL: URL(string: "https://example.test/api/v1")!),
      persistence: persistence,
      defaults: defaults
    )
    let recipe = RecipeSummary(id: "recipe_1", name: "番茄炒蛋")
    let first = ChatSession(id: "first", title: "First")
    let second = ChatSession(
      id: "second", title: "Second",
      messages: [
        ChatMessage(role: .assistant, text: "recipe", recipes: [recipe])
      ])
    model.sessions = [first, second]
    model.activeSessionID = first.id
    model.openFavorite(FavoriteRecipe(recipe: recipe, sessionID: second.id))

    XCTAssertEqual(model.activeSessionID, second.id)
    XCTAssertEqual(model.selectedRecipeID, recipe.id)
  }

  @MainActor
  func testLanguageAndPronunciationPersistAcrossModelRecreation() throws {
    let persistence = try PersistenceController(inMemory: true)
    let defaults = UserDefaults(suiteName: "MurphyCoreTests.\(UUID().uuidString)")!
    let first = AppModel(
      api: APIClient(baseURL: URL(string: "https://example.test/api/v1")!),
      persistence: persistence,
      defaults: defaults
    )
    first.setLocale(.en)
    first.setPronunciationEnabled(false)
    first.createConversation()

    XCTAssertEqual(first.activeSession?.title, "New Conversation")
    XCTAssertEqual(
      first.conversationTitle(for: ChatSession(title: "新对话")),
      "New Conversation"
    )

    let restored = AppModel(
      api: APIClient(baseURL: URL(string: "https://example.test/api/v1")!),
      persistence: persistence,
      defaults: defaults
    )
    XCTAssertEqual(restored.locale, .en)
    XCTAssertFalse(restored.pronunciationEnabled)
  }

  @MainActor
  func testDefaultWelcomeTextFollowsCurrentLocale() throws {
    let persistence = try PersistenceController(inMemory: true)
    let defaults = UserDefaults(suiteName: "MurphyCoreTests.\(UUID().uuidString)")!
    let model = AppModel(
      api: APIClient(baseURL: URL(string: "https://example.test/api/v1")!),
      persistence: persistence,
      defaults: defaults
    )
    let persistedWelcome = ChatMessage(
      role: .assistant,
      text: "嗨，小厨师！告诉我你有哪些食材，我会推荐适合小朋友的营养菜谱。"
    )

    model.setLocale(.zh)
    XCTAssertEqual(
      model.localizedMessageText(for: persistedWelcome),
      "嗨，小厨师！告诉我你有哪些食材，我会推荐适合小朋友的营养菜谱。"
    )

    model.setLocale(.en)
    XCTAssertEqual(
      model.localizedMessageText(for: persistedWelcome),
      "Hi, little chef! Tell me what ingredients you have and I will find a kid-friendly recipe."
    )
  }

  @MainActor
  func testRecommendationCacheKeyIncludesSettings() throws {
    let persistence = try PersistenceController(inMemory: true)
    let defaults = UserDefaults(suiteName: "MurphyCoreTests.\(UUID().uuidString)")!
    let model = AppModel(
      api: APIClient(baseURL: URL(string: "https://example.test/api/v1")!),
      persistence: persistence,
      defaults: defaults
    )
    let ingredients = [Ingredient(name: "番茄")]
    let original = model.recommendationCacheKey(ingredients)
    model.setLocale(.en)
    let english = model.recommendationCacheKey(ingredients)
    model.setPronunciationEnabled(false)
    let withoutPinyin = model.recommendationCacheKey(ingredients)

    XCTAssertNotEqual(original, english)
    XCTAssertNotEqual(english, withoutPinyin)
    model.exclusions=["Milk"]
    let dairyFree=model.recommendationCacheKey(ingredients)
    XCTAssertNotEqual(withoutPinyin,dairyFree)
    model.filters="easy"
    XCTAssertNotEqual(dairyFree,model.recommendationCacheKey(ingredients))
  }

  @MainActor
  func testSeasonalSuggestionCreatesIngredientConfirmationMessages() throws {
    let persistence = try PersistenceController(inMemory: true)
    let defaults = UserDefaults(suiteName: "MurphyCoreTests.\(UUID().uuidString)")!
    let model = AppModel(
      api: APIClient(baseURL: URL(string: "https://example.test/api/v1")!),
      persistence: persistence,
      defaults: defaults
    )
    model.createConversation()

    model.selectSeasonalSuggestion(SeasonalSuggestion(name: "南瓜", reason: "香甜好做"))

    XCTAssertEqual(model.activeIngredients.map(\.name), ["南瓜"])
    XCTAssertEqual(model.activeSession?.title, "南瓜")
    XCTAssertEqual(model.activeSession?.messages.suffix(2).first?.role, .user)
    XCTAssertEqual(model.activeSession?.messages.last?.ingredients.map(\.name), ["南瓜"])
  }

  @MainActor
  func testRecommendationLoadingStateStartsImmediatelyAndResetsAfterCompletion() async throws {
    StubURLProtocol.handler = { request in
      XCTAssertEqual(request.url?.path, "/api/v1/recommendations/recipes/stream")
      let response = HTTPURLResponse(
        url: request.url!, statusCode: 200, httpVersion: nil,
        headerFields: ["Content-Type": "text/event-stream"]
      )!
      return (response, Data("data: {\"type\":\"finish\",\"id\":\"1\"}\n\n".utf8))
    }

    let persistence = try PersistenceController(inMemory: true)
    let model = AppModel(api: makeClient(), persistence: persistence)
    let session = ChatSession(
      id: "recommendation-loading",
      ingredients: [Ingredient(name: "南瓜")],
      messages: [
        ChatMessage(role: .assistant, text: "确认食材", ingredients: [Ingredient(name: "南瓜")])
      ]
    )
    model.sessions = [session]
    model.activeSessionID = session.id

    model.recommendRecipes(force: true)

    XCTAssertTrue(model.isRecommendingRecipes)
    for _ in 0..<100 where model.isRecommendingRecipes {
      try await Task.sleep(for: .milliseconds(20))
    }
    XCTAssertFalse(model.isRecommendingRecipes)
  }

  func testRecipeMarkdownComposerProvidesStructuredFallback() {
    let recipe = RecipeSummary(
      id: "recipe_1",
      name: "番茄炒蛋",
      estimatedTimeMinutes: 20,
      riskAlerts: ["热锅请家长操作"]
    )
    let markdown = RecipeMarkdownComposer.summary(recipe, locale: .zh)
    XCTAssertTrue(markdown.contains("## 番茄炒蛋"))
    XCTAssertTrue(markdown.contains("安全提醒"))
  }

  @MainActor
  func testOnlyPreparedRecipesExposeVideoAction() throws {
    let persistence = try PersistenceController(inMemory: true)
    let model = AppModel(
      api: APIClient(baseURL: URL(string: "https://example.test/api/v1")!),
      persistence: persistence
    )

    XCTAssertTrue(model.hasConfiguredVideo(for: RecipeSummary(id: "tomato", name: " 番茄炒蛋 ")))
    XCTAssertTrue(model.hasConfiguredVideo(for: RecipeSummary(id: "chicken", name: "凉拌手撕鸡")))
    XCTAssertFalse(model.hasConfiguredVideo(for: RecipeSummary(id: "no-video", name: "番茄鸡蛋面")))
  }

  @MainActor
  func testRecipeDetailStreamsInlineWithoutAppendingChatMessage() async throws {
    StubURLProtocol.handler = { request in
      XCTAssertEqual(request.url?.path, "/api/v1/recipes/detail/stream")
      let response = HTTPURLResponse(
        url: request.url!, statusCode: 200, httpVersion: nil,
        headerFields: ["Content-Type": "text/event-stream"]
      )!
      let body = """
        data: {"type":"text-delta","id":"1","delta":"## 烹饪步骤\\n"}

        data: {"type":"card","id":"2","cardType":"recipe-detail","props":{"data":{"id":"recipe_1","name":"番茄炒蛋","prepTimeMinutes":5,"cookTimeMinutes":10,"ingredients":[{"name":"番茄","quantity":"2个"}],"steps":[{"id":"step_1","title":"准备","description":"洗净番茄","tip":"轻轻洗","riskLevel":"low","requiresParentAssist":false},{"id":"step_2","title":"切配","description":"切好番茄","tip":"大小均匀","riskLevel":"medium","requiresParentAssist":true},{"id":"step_3","title":"炒蛋","description":"炒熟鸡蛋","tip":"刚凝固即可","riskLevel":"high","requiresParentAssist":true},{"id":"step_4","title":"炒番茄","description":"炒出汤汁","tip":"中小火翻炒","riskLevel":"high","requiresParentAssist":true},{"id":"step_5","title":"合炒","description":"拌匀装盘","tip":"均匀裹汁","riskLevel":"medium","requiresParentAssist":true}]}}}

        data: {"type":"finish","id":"3"}

        """
      return (response, Data(body.utf8))
    }

    let persistence = try PersistenceController(inMemory: true)
    let model = AppModel(api: makeClient(), persistence: persistence)
    let recipe = RecipeSummary(id: "recipe_1", name: "番茄炒蛋")
    let session = ChatSession(
      id: "session_1",
      ingredients: [Ingredient(name: "番茄")],
      messages: [ChatMessage(role: .assistant, text: "推荐", recipes: [recipe])]
    )
    model.sessions = [session]
    model.activeSessionID = session.id
    let originalMessageCount = session.messages.count

    model.loadDetail(for: recipe)
    for _ in 0..<100 where model.recipeDetailStates[recipe.id] != .complete {
      try await Task.sleep(for: .milliseconds(20))
    }

    XCTAssertEqual(model.activeSession?.messages.count, originalMessageCount)
    XCTAssertEqual(model.recipeDetails[recipe.id]?.steps.first?.title, "准备")
    XCTAssertEqual(model.recipeDetailStates[recipe.id], .complete)
  }

  @MainActor
  func testRecipeDetailAcceptsSalvagedStepsFromTruncatedServerResponse() async throws {
    StubURLProtocol.handler = { request in
      XCTAssertEqual(request.url?.path, "/api/v1/recipes/detail/stream")
      let response = HTTPURLResponse(
        url: request.url!, statusCode: 200, httpVersion: nil,
        headerFields: ["Content-Type": "text/event-stream"]
      )!
      let body = """
        data: {"type":"card","id":"2","cardType":"recipe-detail","props":{"data":{"id":"recipe_salvaged","name":"清炒菠菜","prepTimeMinutes":4,"cookTimeMinutes":6,"ingredients":[{"name":"菠菜","quantity":"1把"}],"steps":[{"id":"step_1","title":"清洗菠菜","description":"把菠菜洗净。","tip":"逐片冲洗。","riskLevel":"low","requiresParentAssist":false},{"id":"step_2","title":"炒菠菜","description":"家长把菠菜炒熟。","tip":"看到叶片变软即可。","riskLevel":"high","requiresParentAssist":true}]}}}

        """
      return (response, Data(body.utf8))
    }

    let persistence = try PersistenceController(inMemory: true)
    let model = AppModel(api: makeClient(), persistence: persistence)
    let recipe = RecipeSummary(id: "recipe_salvaged", name: "清炒菠菜")
    let session = ChatSession(
      id: "session_salvaged",
      ingredients: [Ingredient(name: "菠菜")],
      messages: [ChatMessage(role: .assistant, text: "推荐", recipes: [recipe])]
    )
    model.sessions = [session]
    model.activeSessionID = session.id

    model.loadDetail(for: recipe)
    for _ in 0..<100 where model.recipeDetailStates[recipe.id] == .streaming {
      try await Task.sleep(for: .milliseconds(20))
    }

    XCTAssertEqual(model.recipeDetails[recipe.id]?.steps.count, 2)
    XCTAssertEqual(model.recipeDetailStates[recipe.id], .complete)
  }

  @MainActor
  func testRecipeDetailCoalescesRepeatedLoadsWhileRequestIsInFlight() async throws {
    let requestCount = LockedCounter()
    StubURLProtocol.handler = { request in
      XCTAssertEqual(request.url?.path, "/api/v1/recipes/detail/stream")
      _ = requestCount.increment()
      Thread.sleep(forTimeInterval: 0.25)
      let response = HTTPURLResponse(
        url: request.url!, statusCode: 200, httpVersion: nil,
        headerFields: ["Content-Type": "text/event-stream"]
      )!
      let body = """
        data: {"type":"card","id":"2","cardType":"recipe-detail","props":{"data":{"id":"recipe_deduplicated","name":"南瓜泥","prepTimeMinutes":4,"cookTimeMinutes":8,"ingredients":[{"name":"南瓜","quantity":"1块"}],"steps":[{"id":"step_1","title":"蒸熟南瓜","description":"把南瓜蒸软并压成泥。","tip":"用勺背轻压。","riskLevel":"medium","requiresParentAssist":true}]}}}

        """
      return (response, Data(body.utf8))
    }

    let persistence = try PersistenceController(inMemory: true)
    let model = AppModel(api: makeClient(), persistence: persistence)
    let recipe = RecipeSummary(id: "recipe_deduplicated", name: "南瓜泥")
    let session = ChatSession(
      id: "session_deduplicated",
      ingredients: [Ingredient(name: "南瓜")],
      messages: [ChatMessage(role: .assistant, text: "推荐", recipes: [recipe])]
    )
    model.sessions = [session]
    model.activeSessionID = session.id

    model.loadDetail(for: recipe, force: true)
    for _ in 0..<100 where requestCount.value == 0 {
      try await Task.sleep(for: .milliseconds(10))
    }
    model.loadDetail(for: recipe, force: true)
    for _ in 0..<100 where model.recipeDetailStates[recipe.id] == .streaming {
      try await Task.sleep(for: .milliseconds(20))
    }

    XCTAssertEqual(requestCount.value, 1)
    XCTAssertEqual(model.recipeDetailStates[recipe.id], .complete)
  }

  @MainActor
  func testRecipeDetailCacheKeyIncludesPromptRecipeIngredientsAndPreferences() throws {
    let persistence = try PersistenceController(inMemory: true)
    let defaults = UserDefaults(suiteName: #function)!
    defaults.removePersistentDomain(forName: #function)
    let model = AppModel(
      api: makeClient(),
      persistence: persistence,
      defaults: defaults
    )
    let recipe = RecipeSummary(id: "recipe_1", name: " 番茄炒蛋 ")
    let ingredients = [Ingredient(name: "番茄"), Ingredient(name: "鸡蛋")]
    let original = model.recipeDetailCacheKey(recipe, ingredients: ingredients)

    XCTAssertTrue(original.hasPrefix("mastra-v1:番茄炒蛋:"))
    XCTAssertNotEqual(
      original,
      model.recipeDetailCacheKey(
        RecipeSummary(id: "recipe_2", name: "番茄鸡蛋面"),
        ingredients: ingredients
      )
    )
    XCTAssertNotEqual(
      original,
      model.recipeDetailCacheKey(recipe, ingredients: [Ingredient(name: "番茄")])
    )

    model.setPronunciationEnabled(!model.pronunciationEnabled)
    XCTAssertNotEqual(original, model.recipeDetailCacheKey(recipe, ingredients: ingredients))
  }

  func testFindRecipesIntentQueuesForegroundRoute() async throws {
    _ = await IntentHandoffStore.shared.consumeRoutes()
    let intent = FindRecipesIntent()
    intent.ingredients = "番茄 鸡蛋"
    intent.locale = .chinese
    _ = try await intent.perform()
    let routes = await IntentHandoffStore.shared.consumeRoutes()
    XCTAssertEqual(routes, [.findRecipes(text: "番茄 鸡蛋", locale: .zh)])
  }

  func testOpenSavedRecipeIntentQueuesRecipeRoute() async throws {
    _ = await IntentHandoffStore.shared.consumeRoutes()
    let intent = OpenSavedRecipeIntent()
    intent.recipe = RecipeEntity(id: "recipe_1", name: "番茄炒蛋")
    _ = try await intent.perform()
    let routes = await IntentHandoffStore.shared.consumeRoutes()
    XCTAssertEqual(routes, [.openRecipe(id: "recipe_1")])
  }

  func testAddIngredientsIntentRejectsEmptyInputWithoutQueueingRoute() async throws {
    _ = await IntentHandoffStore.shared.consumeRoutes()
    let intent = AddIngredientsIntent()
    intent.ingredients = "   "
    _ = try await intent.perform()
    let routes = await IntentHandoffStore.shared.consumeRoutes()
    XCTAssertTrue(routes.isEmpty)
  }
}
