import MurphyCore
import XCTest

@testable import MurphyCookbook

@MainActor
final class PhoneCatalogTests: XCTestCase {
  func testIngredientPhotoBounds() throws {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    for width in [640, 2560] {
      let size = CGSize(width: width, height: width / 2)
      let source = UIGraphicsImageRenderer(size: size, format: format).image { _ in }
      let data = try XCTUnwrap(source.ingredientJPEG)
      let result = try XCTUnwrap(UIImage(data: data))
      XCTAssertEqual(result.size.width, min(1280, size.width))
      XCTAssertEqual(result.size.height, result.size.width / 2)
    }
  }

  func testCatalogAssetsAndDirections() {
    XCTAssertEqual(Set(PhoneDish.all.map(\.summary.id)).count, PhoneDish.all.count)
    for item in PhoneDish.all {
      XCTAssertNotNil(UIImage(named: item.photo))
      XCTAssertFalse(item.steps.isEmpty)
      XCTAssertFalse(item.summary.ingredients?.isEmpty ?? true)
      XCTAssertNotNil(ChatStore.localSwap(item.summary), item.photo)
      XCTAssertEqual(item.summary.bundledDish?.photo, item.photo)
    }
    for item in PantryItem.all {
      XCTAssertNotNil(UIImage(named: item.id))
      XCTAssertEqual(PantryItem.photo(for: item.name), item.id)
    }
    XCTAssertTrue(PhoneDish.all[0].summary.matches("PARMESAN"))
    XCTAssertFalse(PhoneDish.all[0].summary.matches("salmon"))
  }

  func testRecentRecipesProgressAndIngredientMerging() throws {
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = AppModel(
      api: .configured(), persistence: try PersistenceController(inMemory: true), defaults: defaults
    )
    model.createConversation()
    model.mergeIngredients([
      Ingredient(name: "Egg"), Ingredient(name: "egg"), Ingredient(name: "番茄"),
    ])
    let originalLocale = UserDefaults.standard.string(forKey: "murphy.locale")
    defer { UserDefaults.standard.set(originalLocale, forKey: "murphy.locale") }
    UserDefaults.standard.set("en", forKey: "murphy.locale")
    XCTAssertEqual(model.activeIngredients.map(\.phoneName), ["Egg", "Tomato"])
    UserDefaults.standard.set("zh", forKey: "murphy.locale")
    XCTAssertEqual(model.activeIngredients.map(\.phoneName), ["鸡蛋", "番茄"])
    let kitchen = PhoneKitchen(model, defaults: defaults)
    let dish = PhoneDish.all[0]
    kitchen.open(dish.summary)
    kitchen.open(dish.summary)
    kitchen.saveProgress(CookingProgress(recipe: dish.summary, steps: dish.steps, index: 0))
    kitchen.moveStep(by: -1)
    XCTAssertEqual(kitchen.progress?.index, 0)
    kitchen.moveStep(by: 1)
    let restored = PhoneKitchen(model, defaults: defaults)
    XCTAssertEqual(restored.recents, [dish.summary])
    XCTAssertEqual(restored.progress?.index, 1)
    restored.clearRecents()
    restored.saveProgress(nil)
    XCTAssertNil(PhoneKitchen(model, defaults: defaults).progress)
    XCTAssertTrue(PhoneKitchen(model, defaults: defaults).recents.isEmpty)
  }
}

extension PhoneCatalogTests {
  func testCollectionAndPhotography() {
    XCTAssertEqual(
      Meal.allCases.map { meal in PhoneDish.all.filter { $0.meal == meal }.count },
      [6, 6, 6, 5, 4, 3])
    XCTAssertGreaterThanOrEqual(Set(PantryItem.all.map(\.id)).count, 30)
    XCTAssertGreaterThanOrEqual(PhoneDish.all.filter { $0.stepImages.count >= 2 }.count, 6)
    for dish in PhoneDish.all {
      XCTAssertFalse(dish.tools.isEmpty)
      XCTAssertFalse(dish.fact.isEmpty)
      XCTAssertEqual(dish.stepImages.count, dish.steps.count, dish.photo)
      XCTAssertEqual(Set(dish.stepImages).count, dish.steps.count, dish.photo)
      for image in dish.stepImages { XCTAssertNotNil(UIImage(named: image), image) }
      XCTAssertTrue(dish.timers.allSatisfy { dish.steps.indices.contains($0.key) && $0.value > 0 })
    }
  }
  func testExclusionsAndFeedbackSurviveRestart() throws {
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = AppModel(
      api: .configured(), persistence: try PersistenceController(inMemory: true), defaults: defaults
    )
    let kitchen = PhoneKitchen(model, defaults: defaults)
    let pasta = PhoneDish.all[0].summary
    kitchen.open(pasta)
    kitchen.prefs.finish(pasta)
    kitchen.prefs.ratings[pasta.id] = true
    kitchen.prefs.avoid = [.milk, .soy, .wheat, .peanuts, .fish]
    let restored = PhoneKitchen(model, defaults: defaults)
    XCTAssertEqual(restored.prefs.total, 1)
    XCTAssertEqual(restored.prefs.cooked, [pasta])
    XCTAssertFalse(restored.recipes.contains(pasta))
    XCTAssertFalse(restored.prefs.allows(RecipeSummary(id: "unknown", name: "No details")))
    XCTAssertTrue(
      restored.ranked(on: .now).allSatisfy { $0.contains.isDisjoint(with: restored.prefs.avoid) })
    restored.prefs.resetLearning()
    XCTAssertEqual(restored.prefs.total, 0)
    XCTAssertFalse(restored.prefs.allows(pasta))
    restored.prefs.avoid.removeAll()
    restored.prefs.ratings[pasta.id] = false
    XCTAssertFalse(restored.ranked(on: .now).contains { $0.summary == pasta })
  }
  func testCanonicalChatCardsAndQuietSteps() throws {
    var prefs = KitchenPreferences()
    for dish in PhoneDish.all {
      let wire = RecipeSummary(id: dish.summary.id, name: "Untrusted")
      XCTAssertEqual(try ChatStore.resolve(wire, preferences: prefs), dish.summary)
    }
    XCTAssertThrowsError(
      try ChatStore.resolve(RecipeSummary(id: "murphy.fake", name: "Unknown"), preferences: prefs))
    prefs.avoid = [.milk, .soy, .wheat]
    XCTAssertThrowsError(try ChatStore.resolve(PhoneDish.all[0].summary, preferences: prefs))
    let mix = CookingStep(
      id: "mix", title: "Mix", description: "Stir the yogurt", tip: "", riskLevel: "low",
      requiresParentAssist: false)
    XCTAssertNil(mix.adultLine)
    XCTAssertEqual(mix.spoken, mix.title.phoneText + ". Stir the yogurt")
  }

  func testAdultAndCompletion() {
    var stats = KitchenPreferences()
    let eggs = PhoneDish.all[2]
    XCTAssertTrue(eggs.steps.allSatisfy(\.needsAdult))
    for _ in 0..<3 { stats.finish(eggs.summary) }
    XCTAssertEqual(stats.breakfasts, 3)
    XCTAssertEqual(stats.cooked.count, 1)
    XCTAssertTrue(stats.vegetables.contains("potato"))
    XCTAssertTrue(
      CookingStep(
        id: "x", title: "Get ready", description: "Use a knife", tip: "", riskLevel: "low",
        requiresParentAssist: false
      ).needsAdult)
  }
}

extension PhoneCatalogTests {
  func testMealRankingReuseAndTimerPersistence() throws {
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = AppModel(
      api: .configured(), persistence: try PersistenceController(inMemory: true), defaults: defaults
    )
    model.createConversation()
    model.mergeIngredients([Ingredient(name: "Banana")])
    let kitchen = PhoneKitchen(model, defaults: defaults)
    kitchen.startKitchen()
    XCTAssertTrue(model.activeIngredients.isEmpty)
    XCTAssertTrue(model.sessions.contains { $0.ingredients.first?.name == "Banana" })
    let evening = try XCTUnwrap(
      Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 6, hour: 18)))
    XCTAssertEqual(kitchen.ranked(on: evening).first?.photo, "pastaDish")
    model.mergeIngredients([Ingredient(name: "Banana")])
    kitchen.startKitchen()
    XCTAssertTrue(kitchen.ranked(on: evening).first?.summary.pantryIDs.contains("banana") == true)
    let dish = try XCTUnwrap(PhoneDish.all.first { $0.photo == "bananaOats" })
    let end = Date(timeIntervalSince1970: 1_800_000_000)
    kitchen.saveProgress(
      CookingProgress(recipe: dish.summary, steps: dish.steps, index: 0, deadline: end))
    let restored = PhoneKitchen(model, defaults: defaults)
    XCTAssertEqual(restored.progress?.deadline, end)
    restored.moveStep(by: 1)
    XCTAssertNil(restored.progress?.deadline)
  }
}

extension PhoneCatalogTests {
  func testLiveVideoPlayback() async throws {
    guard let endpoint = ProcessInfo.processInfo.environment["MURPHY_LIVE_URL"],
      let url = URL(string: endpoint), url.host == "lilicoconut.me"
    else { throw XCTSkip("Requires the seeded cloud video catalog") }
    let model = AppModel(
      api: APIClient(baseURL: url), persistence: try PersistenceController(inMemory: true))
    for name in ["番茄炒蛋", "凉拌手撕鸡"] {
      let recipe = RecipeSummary(id: "video-\(name)", name: name)
      await model.loadVideo(for: recipe)
      XCTAssertEqual(model.presentedSheet, .video(recipeID: recipe.id))
      let video = try XCTUnwrap(model.recipeVideos[recipe.id])
      XCTAssertEqual(video.recipeName, name)
      XCTAssertTrue(video.videoURL.hasPrefix("https://lilicoconut.me/videos/"))
      let player = try RecipeVideoPlayerModel(
        url: XCTUnwrap(URL(string: video.videoURL)), fallbackDuration: 0)
      player.toggleMute()
      player.startMonitoring()
      defer { player.stop() }
      for _ in 0..<200 {
        if !player.isLoading || player.errorMessage != nil { break }
        try await Task.sleep(for: .milliseconds(100))
      }
      XCTAssertNil(player.errorMessage)
      XCTAssertGreaterThan(player.duration, 1)
      player.setPlaybackRate(1.5)
      player.togglePlayback()
      for _ in 0..<150 {
        if player.currentTime > 0.3 || player.errorMessage != nil { break }
        try await Task.sleep(for: .milliseconds(100))
      }
      XCTAssertGreaterThan(player.currentTime, 0.3)
      player.stop()
      XCTAssertFalse(player.isPlaying)
      model.presentedSheet = nil
    }
  }

  // Paid calls require an explicit endpoint in the test host.
  func testLiveKitchen() async throws {
    guard let endpoint = ProcessInfo.processInfo.environment["MURPHY_LIVE_URL"] else {
      throw XCTSkip("Live endpoint disabled")
    }
    let url = try XCTUnwrap(URL(string: endpoint))
    let api = APIClient(baseURL: url)
    let defaults = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
    let persistence = try PersistenceController(inMemory: true)
    let model = AppModel(api: api, persistence: persistence, defaults: defaults)
    await model.bootstrap(includeSeasonalSuggestions: false)
    let kitchen = PhoneKitchen(model, defaults: defaults)
    kitchen.startKitchen()
    model.setLocale(.en)
    await model.parseText("two tomatoes and cooked rice")
    XCTAssertNil(model.errorMessage)
    XCTAssertFalse(model.activeIngredients.isEmpty)
    let voice = try await api.parseIngredients(text: "一个番茄", locale: .zh, voice: true)
    XCTAssertEqual(voice.first?.source, .voice)
    let jpeg = try XCTUnwrap(UIImage(named: "tomato")?.ingredientJPEG)
    let picture = try await api.recognizeImage(
      data: jpeg, mimeType: "image/jpeg", filename: "test.jpg", locale: .zh)
    XCTAssertFalse(picture.isEmpty)
    XCTAssertNotNil(picture.first?.confidence)
    let chat = kitchen.chat
    chat.send(
      "Recommend three quick recipes with the ingredients in my photo", [jpeg], nil, picture,
      kitchen: kitchen)
    for _ in 0..<1100 where chat.busy { try await Task.sleep(for: .milliseconds(100)) }
    let options = try XCTUnwrap(chat.current.lines.last?.cards)
    XCTAssertGreaterThanOrEqual(options.count, 2)
    let attachment = try XCTUnwrap(chat.current.lines.first?.photos.first)
    XCTAssertTrue(FileManager.default.fileExists(atPath: chat.file(attachment).path))
    chat.send("Add the second recipe to my shopping list", [], nil, [], kitchen: kitchen)
    for _ in 0..<1100 where chat.busy { try await Task.sleep(for: .milliseconds(100)) }
    let proposal = try XCTUnwrap(chat.current.lines.last?.proposal)
    XCTAssertEqual(proposal.action, "shopping")
    XCTAssertEqual(proposal.index, 2)
    XCTAssertEqual(proposal.recipe?.id, options.dropFirst().first?.id)
    XCTAssertTrue(kitchen.shopping.items.isEmpty)
    chat.remove(thread: chat.current.id)
    XCTAssertFalse(FileManager.default.fileExists(atPath: chat.file(attachment).path))
    let knowledge = try await api.ingredientKnowledge(name: "番茄", locale: .zh, pinyinMode: false)
    XCTAssertFalse(knowledge.kidFact.isEmpty)
    kitchen.prefs.avoid = [.milk]
    model.filters = "Easy dishes in 15 minutes."
    model.recommendRecipes(force: true)
    for _ in 0..<1100 where model.isRecommendingRecipes {
      try await Task.sleep(for: .milliseconds(100))
    }
    let recipe = try XCTUnwrap(model.activeSession?.messages.last?.recipes.first)
    XCTAssertTrue(kitchen.prefs.allows(recipe))
    await kitchen.toggle(recipe)
    XCTAssertTrue(model.isFavorite(recipe.id))
    let restored = AppModel(api: api, persistence: persistence, defaults: defaults)
    await restored.bootstrap(includeSeasonalSuggestions: false)
    let second = PhoneKitchen(restored, defaults: defaults)
    second.startKitchen()
    let detail = try XCTUnwrap(restored.recipeDetails[recipe.id])
    let step = try XCTUnwrap(detail.steps.first)
    var messages = [[String: String]]()
    for (question, locale) in [
      ("What should I do first?", AppLocale.en), ("请再解释一下这一步。", AppLocale.zh),
    ] {
      var answer = ""
      let events = try await api.ask(
        recipe: recipe, step: step, history: messages, question: question, allergens: ["Milk"],
        locale: locale)
      for try await event in events {
        XCTAssertNotEqual(event.type, "error")
        answer += event.delta ?? ""
      }
      XCTAssertFalse(answer.isEmpty)
      messages.append(["role": "user", "text": question])
      messages.append(["role": "assistant", "text": answer])
    }
    let feedback = try await api.feedback(recipe: recipe, liked: true, locale: .en)
    XCTAssertFalse(feedback.isEmpty)
  }
}

extension PhoneCatalogTests {
  func testChatStorageAndIndependentBranches() throws {
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = AppModel(
      api: .configured(), persistence: try PersistenceController(inMemory: true), defaults: defaults
    )
    let kitchen = PhoneKitchen(model, defaults: defaults)
    let chat = kitchen.chat
    let dish = PhoneDish.all[0].summary
    chat.ask(recipe: dish, kitchen: kitchen)
    XCTAssertEqual(chat.current.recipes, [dish])
    XCTAssertEqual(kitchen.tab, .search)
    let original = Talk(user: true, text: "For two")
    chat.current.lines = [original, Talk(text: "OK", cards: [dish])]
    chat.memory = ["Mild"]
    chat.current.pinned = true
    chat.branch(original, retry: false, kitchen: kitchen)
    let restored = ChatStore(defaults: defaults)
    XCTAssertEqual(restored.current.draft, "For two")
    XCTAssertTrue(restored.current.lines.isEmpty)
    XCTAssertEqual(restored.memory, ["Mild"])
    let saved = try XCTUnwrap(restored.history.first)
    XCTAssertTrue(saved.pinned)
    XCTAssertEqual(saved.lines.last?.cards, [dish])
    restored.remove(thread: saved.id)
    XCTAssertTrue(ChatStore(defaults: defaults).history.isEmpty)
  }

  func testExactPhotoAndShopping() throws {
    let dish = PhoneDish.all[0]
    var generated = RecipeSummary(
      id: "recipe_gen_x", name: dish.summary.name,
      ingredients: [RecipeIngredient(name: "Tomato", quantity: "2")])
    XCTAssertEqual(generated.finishedPhoto, dish.photo)
    generated.name += " remix"
    XCTAssertNil(generated.finishedPhoto)
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let shopping = ShoppingList(defaults: defaults)
    shopping.add(generated, servings: 4)
    shopping.add(name: "tomato", quantity: "3")
    let item = try XCTUnwrap(shopping.items.first)
    XCTAssertEqual(shopping.items.count, 1)
    XCTAssertEqual(item.quantity, "7")
    shopping.toggle(item.id)
    XCTAssertTrue(ShoppingList(defaults: defaults).items[0].checked)
    shopping.remove(item.id)
    XCTAssertTrue(ShoppingList(defaults: defaults).items.isEmpty)
  }
}

private final class RecoveryProtocol: URLProtocol, @unchecked Sendable {
  nonisolated(unsafe) static var unavailable = true
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    if Self.unavailable {
      client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
      return
    }
    let events = """
      data: {"type":"status","code":"scaling","message":"Preparing four servings…","elapsedMs":12}

      : keep-alive

      data: {"type":"text-delta","delta":"Ready"}

      data: {"type":"status","code":"scaled","message":"Serving count set to 4","elapsedMs":380}

      data: {"type":"card","cardType":"serving-change","props":{"data":{"servings":4}}}

      data: {"type":"finish"}

      """
    let response = HTTPURLResponse(
      url: request.url!, statusCode: 200, httpVersion: nil,
      headerFields: ["Content-Type": "text/event-stream"])!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(events.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }
  override func stopLoading() {}
}

extension PhoneCatalogTests {
  func testProgressKeepsOnlyPublicStagesAndStopsAtCompletion() throws {
    let start = Date.now
    var progress = ReplyProgress(started: start)
    progress.record("connecting", "Connecting", at: start)
    progress.record("connecting", "Connecting", at: start)
    let delta = try JSONDecoder().decode(
      StreamEvent.self, from: Data(#"{"type":"text-delta","delta":"Example"}"#.utf8))
    progress.record(delta)
    XCTAssertEqual(progress.stages.count, 1)
    XCTAssertEqual(progress.seconds(at: start.addingTimeInterval(8)), 8)
    progress.record("retry", "Trying again", at: start.addingTimeInterval(19))
    XCTAssertEqual(progress.stages.last?.milliseconds, 19000)
    progress.complete(at: start.addingTimeInterval(21))
    progress.record("late", "Late")
    XCTAssertEqual(progress.seconds(at: start.addingTimeInterval(40)), 21)
    XCTAssertEqual(progress.stages.map(\.code), ["connecting", "retry"])
  }

  func testServingRetryRetainsDishAndAmounts() async throws {
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [RecoveryProtocol.self]
    let api = APIClient(
      baseURL: URL(string: "https://example.invalid/api/v1")!,
      session: URLSession(configuration: config))
    let model = AppModel(
      api: api, persistence: try PersistenceController(inMemory: true), defaults: defaults)
    let kitchen = PhoneKitchen(model, defaults: defaults)
    let chat = kitchen.chat
    let recipe = try XCTUnwrap(PhoneDish.all.first { $0.photo == "tofuRice" }).summary
    let scaled = recipe.chatSnapshot(servings: 3, detail: nil)
    XCTAssertEqual(scaled.ingredients?.first?.quantity, "15 oz")
    XCTAssertEqual(scaled.servings, 3)
    RecoveryProtocol.unavailable = true
    chat.ask(recipe: recipe, kitchen: kitchen, servings: 3)
    chat.send("改成四人份", [], nil, [], kitchen: kitchen)
    for _ in 0..<100 where chat.busy { try await Task.sleep(for: .milliseconds(30)) }
    let error = try XCTUnwrap(chat.current.lines.last)
    XCTAssertEqual(error.failure, .connection)
    XCTAssertEqual(ChatStore(defaults: defaults).current.lines.last?.failure, .connection)
    RecoveryProtocol.unavailable = false
    chat.branch(error, retry: true, kitchen: kitchen)
    for _ in 0..<100 where chat.busy { try await Task.sleep(for: .milliseconds(30)) }
    XCTAssertFalse(chat.busy)
    let restored = ChatStore(defaults: defaults).current
    XCTAssertEqual(restored.lines.count, 2)
    XCTAssertEqual(restored.lines.last?.cards, [recipe])
    XCTAssertEqual(restored.selectedServings, 4)
    XCTAssertNil(chat.progress)
    XCTAssertEqual(restored.lines.last?.text, "Ready")
    XCTAssertEqual(
      restored.lines.last?.progress?.stages.map(\.code), ["connecting", "scaling", "scaled"])
    XCTAssertNotNil(restored.lines.last?.progress?.duration)
    XCTAssertEqual(restored.contextServings, 3)
    XCTAssertEqual(
      recipe.chatSnapshot(servings: restored.selectedServings, detail: nil)
        .ingredients?.first?.quantity, "20 oz")
    XCTAssertEqual(ChatFailure.classify(URLError(.timedOut)), .timeout)
    XCTAssertEqual(ChatFailure.classify(URLError(.notConnectedToInternet)), .offline)
    XCTAssertEqual(ChatFailure.classify(URLError(.networkConnectionLost)), .interrupted)
    XCTAssertEqual(ChatFailure.classify(URLError(.cannotParseResponse)), .generation)
  }

  func testBilingualOfflineActions() throws {
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = AppModel(
      api: .configured(), persistence: try PersistenceController(inMemory: true),
      defaults: defaults)
    let recipe = try XCTUnwrap(PhoneDish.all.first { $0.photo == "tofuRice" }).summary
    for locale in [AppLocale.en, .zh] {
      model.setLocale(locale)
      let en = locale == .en
      func local(_ query: String) throws -> Talk {
        try XCTUnwrap(ChatStore.localAction(query, recipe: recipe, servings: 4, model: model))
      }
      let four = try local(en ? "Make it for four" : "改成四人份")
      XCTAssertEqual(four.cards, [recipe])
      XCTAssertEqual(four.servings, 4)
      let swap = try local(en ? "What can I substitute?" : "有什么食材可以替换？")
      XCTAssertTrue(swap.text.contains(en ? "cauliflower" : "菜花"))
      let proposal = try XCTUnwrap(local(en ? "Add to my shopping list" : "加入购物清单").proposal)
      XCTAssertEqual(proposal.action, "shopping")
      XCTAssertEqual(proposal.servings, 4)
      let list = ShoppingList(defaults: defaults)
      XCTAssertTrue(list.items.isEmpty)
      list.add(try XCTUnwrap(proposal.recipe), servings: proposal.servings)
      XCTAssertEqual(list.items.first?.quantity, "20 oz")
      for item in list.items { list.remove(item.id) }
    }
  }

  func testLiveBilingualShortcuts() async throws {
    guard let endpoint = ProcessInfo.processInfo.environment["MURPHY_LIVE_URL"],
      let url = URL(string: endpoint), url.host == "127.0.0.1"
    else { throw XCTSkip("Requires local Murphy 3 API") }
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = AppModel(
      api: APIClient(baseURL: url), persistence: try PersistenceController(inMemory: true),
      defaults: defaults)
    let kitchen = PhoneKitchen(model, defaults: defaults)
    let recipe = try XCTUnwrap(PhoneDish.all.first { $0.photo == "tofuRice" }).summary
    let chat = kitchen.chat
    for locale in [AppLocale.zh, .en] {
      model.setLocale(locale)
      let en = locale == .en
      func ask(_ message: String) async throws -> Talk {
        chat.ask(recipe: recipe, kitchen: kitchen, servings: 3)
        chat.send(message, [], nil, [], kitchen: kitchen)
        for _ in 0..<1100 where chat.busy { try await Task.sleep(for: .milliseconds(100)) }
        let answer = try XCTUnwrap(chat.current.lines.last)
        XCTAssertFalse(answer.failed)
        XCTAssertFalse(answer.local)
        XCTAssertFalse(answer.text.isEmpty)
        return answer
      }
      let scaled = try await ask(en ? "Make it for four" : "改成四人份")
      XCTAssertEqual(scaled.cards, [recipe])
      XCTAssertEqual(scaled.servings, 4)
      let substitution = try await ask(en ? "What can I substitute?" : "有什么食材可以替换？")
      XCTAssertNil(substitution.proposal)
      let shopping = try await ask(en ? "Add to my shopping list" : "加入购物清单")
      XCTAssertEqual(shopping.proposal?.action, "shopping")
      XCTAssertEqual(shopping.proposal?.servings, 3)
      XCTAssertTrue(kitchen.shopping.items.isEmpty)
    }
  }
}

extension PhoneCatalogTests {
  func testChatDirectionsStayInConversationAndKeepServings() throws {
    let suite = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = AppModel(
      api: .configured(), persistence: try PersistenceController(inMemory: true), defaults: defaults
    )
    let kitchen = PhoneKitchen(model, defaults: defaults)
    let dish = PhoneDish.all[0]
    kitchen.chat.ask(recipe: dish.summary, kitchen: kitchen, servings: 4)
    kitchen.chat.send("做法", [], nil, [], kitchen: kitchen)
    XCTAssertNil(kitchen.progress)
    XCTAssertNil(kitchen.opened)
    XCTAssertFalse(kitchen.chat.busy)
    XCTAssertEqual(kitchen.chat.current.lines.last?.directions, true)
    let restored = ChatStore(defaults: defaults)
    XCTAssertEqual(restored.current.recipes, [dish.summary])
    XCTAssertEqual(restored.current.selectedServings, 4)
    XCTAssertEqual(restored.current.lines.last?.directions, true)
    kitchen.prefs.avoid = [.wheat]
    kitchen.chat.showDirections(dish.summary, servings: 4, kitchen: kitchen)
    XCTAssertEqual(kitchen.chat.current.lines.count, 2)
    kitchen.chat.remove(thread: kitchen.chat.current.id)
  }
}
