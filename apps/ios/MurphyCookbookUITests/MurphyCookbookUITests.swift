import XCTest

@MainActor
final class MurphyCookbookUITests: XCTestCase {
  override func setUp() async throws {
    try await super.setUp()
    let tablet = await MainActor.run { UIDevice.current.userInterfaceIdiom == .pad }
    try XCTSkipUnless(tablet, "iPad conversation interface")
  }

  private func makeApp(
    demo: Bool = false,
    slowDetail: Bool = false,
    slowRecommendation: Bool = false,
    draft: String? = nil
  ) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-murphy.onboarding-complete", "YES", "-murphy.locale", "zh"]
    if demo { app.launchArguments.append("-ui-testing-agent-demo") }
    if slowDetail { app.launchArguments.append("-ui-testing-slow-detail") }
    if slowRecommendation { app.launchArguments.append("-ui-testing-slow-recommendation") }
    if let draft { app.launchArguments += ["-ui-testing-draft", draft] }
    return app
  }

  private func keepScreenshot(named name: String) {
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  func testOnboardingEntersAgentChat() {
    let app = XCUIApplication()
    app.launchArguments = ["-ui-testing-show-onboarding", "-murphy.locale", "zh"]
    XCUIDevice.shared.orientation = .landscapeLeft
    app.launch()

    XCTAssertTrue(
      app.descendants(matching: .any)["onboarding-carousel"].waitForExistence(timeout: 5)
    )
    XCTAssertTrue(app.descendants(matching: .any)["onboarding-brand"].exists)
    XCTAssertTrue(app.images["onboarding-scene-image-1"].exists)
    XCTAssertEqual(app.buttons["onboarding-page-1"].value as? String, "current")
    XCTAssertEqual(app.buttons["onboarding-language-zh"].value as? String, "selected")

    app.buttons["onboarding-next"].tap()
    XCTAssertEqual(app.buttons["onboarding-page-2"].value as? String, "current")
    XCTAssertTrue(app.staticTexts["识别食材"].exists)

    app.buttons["onboarding-language-en"].tap()
    XCTAssertEqual(app.buttons["onboarding-language-en"].value as? String, "selected")
    XCTAssertTrue(app.staticTexts["Recognize Ingredients"].exists)
    keepScreenshot(named: "Opening carousel - landscape")

    let enter = app.buttons["enter-app"]
    XCTAssertTrue(enter.exists)
    enter.tap()
    XCTAssertTrue(app.textFields["ingredient-input"].waitForExistence(timeout: 8))
  }

  func testMainScreenKeepsPreferencesAndFavoritesOutOfConversation() {
    let app = makeApp(demo: true)
    XCUIDevice.shared.orientation = .portrait
    app.launch()

    XCTAssertTrue(app.otherElements["chat-column"].waitForExistence(timeout: 8))
    XCTAssertTrue(app.buttons["open-settings"].exists)
    XCTAssertTrue(app.buttons["new-conversation"].exists)
    XCTAssertFalse(app.otherElements["agent-navigation-title"].exists)
    XCTAssertFalse(app.buttons["open-favorites"].exists)
    XCTAssertFalse(app.buttons["pronunciation-toggle"].exists)
    XCTAssertFalse(app.buttons["language-picker"].exists)
    XCTAssertTrue(app.buttons["add-attachment"].exists)
    XCTAssertFalse(app.buttons["take-ingredient-photo"].exists)
    XCTAssertFalse(app.buttons["choose-ingredient-photo"].exists)
    XCTAssertTrue(app.staticTexts["current-user-name"].exists)
    XCTAssertTrue(app.images["current-user-avatar"].exists)
    let seasonalTitle = app.staticTexts["seasonal-suggestions-title"]
    let seasonalIngredient = app.buttons["seasonal-ingredient-南瓜"]
    let input = app.textFields["ingredient-input"]
    XCTAssertTrue(seasonalTitle.exists)
    XCTAssertTrue(seasonalIngredient.exists)
    XCTAssertTrue(input.exists)
    XCTAssertLessThan(seasonalTitle.frame.maxY, seasonalIngredient.frame.minY)
    XCTAssertLessThan(seasonalIngredient.frame.maxY, input.frame.minY)
    seasonalIngredient.tap()
    XCTAssertTrue(app.staticTexts["南瓜"].waitForExistence(timeout: 3))
    keepScreenshot(named: "Agent conversation - portrait")
  }

  func testRecommendRecipesButtonShowsLoadingState() {
    let app = makeApp(demo: true, slowRecommendation: true)
    XCUIDevice.shared.orientation = .portrait
    app.launch()

    let seasonalIngredient = app.buttons["seasonal-ingredient-南瓜"]
    XCTAssertTrue(seasonalIngredient.waitForExistence(timeout: 8))
    seasonalIngredient.tap()

    let recommendButton = app.buttons["recommend-recipes"]
    XCTAssertTrue(recommendButton.waitForExistence(timeout: 3))
    XCTAssertEqual(recommendButton.value as? String, "idle")
    recommendButton.tap()

    XCTAssertEqual(recommendButton.value as? String, "loading")
    XCTAssertEqual(recommendButton.label, "正在推荐…")
    keepScreenshot(named: "Recommend recipes button loading")
  }

  func testRecipeCardsShowPinyinAndOnlyPreparedVideoAction() {
    let app = makeApp(demo: true)
    XCUIDevice.shared.orientation = .portrait
    app.launch()

    let allElements = app.descendants(matching: .any)
    let firstCard = app.buttons["recipe-ui-demo-recipe"]
    let secondCard = app.buttons["recipe-ui-demo-no-video-recipe"]
    XCTAssertTrue(firstCard.waitForExistence(timeout: 8))
    XCTAssertTrue(secondCard.exists)
    XCTAssertGreaterThan(firstCard.frame.width, app.frame.width * 0.55)
    XCTAssertEqual(firstCard.frame.width, secondCard.frame.width, accuracy: 24)
    XCTAssertLessThan(firstCard.frame.height, 380)
    XCTAssertLessThan(secondCard.frame.height, 380)
    XCTAssertLessThan(firstCard.frame.maxY, secondCard.frame.minY)
    XCTAssertFalse(allElements["recipe-image-ui-demo-recipe"].exists)
    XCTAssertFalse(allElements["recipe-image-ui-demo-no-video-recipe"].exists)
    XCTAssertTrue(allElements["recipe-pinyin-ui-demo-recipe"].exists)
    XCTAssertTrue(allElements["recipe-pinyin-ui-demo-no-video-recipe"].exists)
    XCTAssertTrue(allElements["recipe-video-ui-demo-recipe"].exists)
    XCTAssertFalse(allElements["recipe-video-ui-demo-no-video-recipe"].exists)
    XCTAssertTrue(app.buttons["recipe-ingredient-番茄"].exists)
    XCTAssertTrue(app.buttons["recipe-ingredient-青菜"].exists)
    let firstTime = allElements["recipe-metadata-time-ui-demo-recipe"]
    let firstDifficulty = allElements["recipe-metadata-difficulty-ui-demo-recipe"]
    let firstAge = allElements["recipe-metadata-age-ui-demo-recipe"]
    XCTAssertTrue(firstTime.exists)
    XCTAssertTrue(firstDifficulty.exists)
    XCTAssertTrue(firstAge.exists)
    XCTAssertEqual(firstTime.label, "烹饪时间，20 分钟")
    XCTAssertEqual(firstDifficulty.label, "难易程度，中等")
    XCTAssertEqual(firstAge.label, "年龄段，8–12岁")
    XCTAssertEqual(firstTime.frame.height, firstDifficulty.frame.height, accuracy: 1)
    XCTAssertEqual(firstDifficulty.frame.height, firstAge.frame.height, accuracy: 1)
    XCTAssertGreaterThanOrEqual(firstTime.frame.height, 56)
    XCTAssertLessThanOrEqual(firstTime.frame.height, 60)

    let secondDifficulty = allElements["recipe-metadata-difficulty-ui-demo-no-video-recipe"]
    XCTAssertEqual(secondDifficulty.label, "难易程度，挑战")

    app.buttons["recipe-ingredient-番茄"].firstMatch.tap()
    XCTAssertTrue(app.otherElements["ingredient-knowledge-sheet"].waitForExistence(timeout: 3))
    app.buttons["完成"].tap()

    allElements["recipe-ui-demo-recipe"].tap()
    XCTAssertTrue(app.staticTexts["洗切番茄"].waitForExistence(timeout: 3))
    XCTAssertTrue(allElements["recipe-ui-demo-recipe"].exists)
  }

  func testConversationSupportsPressDragScrollingWithoutCardCorruption() {
    let app = makeApp(demo: true)
    XCUIDevice.shared.orientation = .portrait
    app.launch()

    let chat = app.otherElements["chat-column"]
    let firstCard = app.buttons["recipe-ui-demo-recipe"]
    XCTAssertTrue(chat.waitForExistence(timeout: 8))
    XCTAssertTrue(firstCard.waitForExistence(timeout: 8))

    firstCard.tap()
    XCTAssertTrue(app.staticTexts["洗切番茄"].waitForExistence(timeout: 3))

    let initialY = firstCard.frame.minY
    let initialWidth = firstCard.frame.width
    let lowerPoint = chat.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.72))
    let upperPoint = chat.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.28))
    lowerPoint.press(forDuration: 0.3, thenDragTo: upperPoint)
    if abs(firstCard.frame.minY - initialY) <= 40 {
      upperPoint.press(forDuration: 0.3, thenDragTo: lowerPoint)
    }

    XCTAssertGreaterThan(
      abs(firstCard.frame.minY - initialY),
      40,
      "The native conversation scroll view should respond to a press-and-drag gesture."
    )
    XCTAssertTrue(firstCard.exists)
    XCTAssertEqual(
      firstCard.frame.width,
      initialWidth,
      accuracy: 1,
      "Dragging the conversation should not corrupt the recipe card layout."
    )
  }

  func testSettingsApplyImmediatelyAndDismiss() {
    let app = makeApp(demo: true)
    app.launch()
    XCTAssertTrue(app.buttons["open-settings"].waitForExistence(timeout: 8))
    let recommendRecipes = app.buttons["recommend-recipes"]
    XCTAssertTrue(recommendRecipes.waitForExistence(timeout: 3))
    XCTAssertEqual(recommendRecipes.label, "推荐菜谱")
    app.buttons["open-settings"].tap()

    XCTAssertTrue(app.otherElements["settings-sheet"].waitForExistence(timeout: 3))
    let pinyin = app.switches["pronunciation-toggle"]
    XCTAssertTrue(pinyin.exists)
    pinyin.tap()
    app.buttons["English"].tap()
    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 2))
    XCTAssertTrue(app.buttons["Done"].exists)
    app.buttons["Done"].tap()
    XCTAssertFalse(app.otherElements["settings-sheet"].waitForExistence(timeout: 2))
    XCTAssertEqual(recommendRecipes.label, "Find Recipes")
    let englishWelcome = app.descendants(matching: .any)[
      "Hi, little chef! Tell me what ingredients you have and I will find a kid-friendly recipe."
    ]
    XCTAssertTrue(
      englishWelcome.waitForExistence(timeout: 3)
    )
    XCTAssertTrue(app.staticTexts["Seasonal Ingredients"].exists)
    XCTAssertEqual(app.staticTexts["current-user-name"].label, "Jiabo")
    XCTAssertEqual(
      app.textFields["ingredient-input"].placeholderValue,
      "Enter ingredients or ask a question"
    )
  }

  func testRecipeVideoUsesLargeBrandedPlayerWithCompleteControls() {
    let app = makeApp(demo: true)
    XCUIDevice.shared.orientation = .landscapeLeft
    app.launch()

    let videoButton = app.descendants(matching: .any)["recipe-video-ui-demo-recipe"]
    XCTAssertTrue(videoButton.waitForExistence(timeout: 8))
    videoButton.tap()

    let videoNavigation = app.navigationBars["番茄炒蛋"]
    XCTAssertTrue(videoNavigation.waitForExistence(timeout: 5))
    XCTAssertGreaterThan(videoNavigation.frame.width, app.frame.width * 0.65)

    let videoSurface = app.otherElements["video-surface"]
    XCTAssertTrue(videoSurface.exists)
    XCTAssertGreaterThan(videoSurface.frame.height, 280)
    XCTAssertTrue(app.sliders["video-progress"].exists)
    XCTAssertTrue(app.buttons["video-seek-backward"].exists)
    XCTAssertTrue(app.buttons["video-play-pause"].exists)
    XCTAssertTrue(app.buttons["video-seek-forward"].exists)
    XCTAssertTrue(app.buttons["video-mute"].exists)
    XCTAssertTrue(app.sliders["video-volume"].exists)
    XCTAssertTrue(app.buttons["video-speed"].exists)

    let centerPlay = app.buttons["video-center-play"]
    XCTAssertTrue(
      centerPlay.waitForExistence(timeout: 15),
      "The configured tomato-and-egg video should become ready to play."
    )
    XCTAssertFalse(app.buttons["video-reload"].exists)
    centerPlay.tap()
    XCTAssertTrue(centerPlay.waitForNonExistence(timeout: 3))

    app.buttons["video-mute"].tap()
    app.buttons["video-speed"].tap()
    XCTAssertTrue(app.buttons["1.5×"].waitForExistence(timeout: 2))
    app.buttons["1.5×"].tap()
    XCTAssertEqual(app.buttons["video-speed"].value as? String, "1.5×")
    keepScreenshot(named: "Recipe video player - landscape")
  }

  func testHistorySidebarIsOnDemand() {
    let app = makeApp(demo: true)
    XCUIDevice.shared.orientation = .landscapeLeft
    app.launch()

    let sidebar = app.descendants(matching: .any)["history-sidebar"]
    let sidebarButton = app.buttons["BackButton"]
    XCTAssertTrue(sidebarButton.waitForExistence(timeout: 8))
    XCTAssertFalse(sidebar.exists)
    sidebarButton.tap()
    XCTAssertTrue(sidebar.waitForExistence(timeout: 3))
    XCTAssertTrue(app.buttons["delete-conversation-ui-demo-session"].exists)
    keepScreenshot(named: "Conversation history sidebar - landscape")
  }

  func testLandscapeUsesWideComposerAndStableRecipeLoading() {
    let app = makeApp(demo: true, slowDetail: true)
    XCUIDevice.shared.orientation = .landscapeLeft
    app.launch()

    let chat = app.otherElements["chat-column"]
    XCTAssertTrue(chat.waitForExistence(timeout: 8))
    XCTAssertGreaterThan(chat.frame.width, chat.frame.height)
    XCTAssertEqual(chat.value as? String, "landscape-adapted")

    let seasonalTitle = app.staticTexts["seasonal-suggestions-title"]
    let seasonalIngredient = app.buttons["seasonal-ingredient-南瓜"]
    let input = app.textFields["ingredient-input"]
    XCTAssertTrue(seasonalTitle.exists)
    XCTAssertTrue(seasonalIngredient.exists)
    XCTAssertTrue(input.exists)
    XCTAssertLessThan(seasonalTitle.frame.maxY, seasonalIngredient.frame.minY)
    XCTAssertLessThan(seasonalIngredient.frame.maxY, input.frame.minY)

    let recipeCard = app.buttons["recipe-ui-demo-no-video-recipe"]
    XCTAssertTrue(recipeCard.exists)
    XCTAssertLessThan(recipeCard.frame.height, 300)
    let collapsedWidth = recipeCard.frame.width
    recipeCard.tap()

    let loading = app.otherElements["recipe-detail-loading-ui-demo-no-video-recipe"]
    XCTAssertTrue(loading.waitForExistence(timeout: 1))
    XCTAssertTrue(app.buttons["stop-detail-ui-demo-no-video-recipe"].exists)
    XCTAssertEqual(recipeCard.frame.width, collapsedWidth, accuracy: 2)
    keepScreenshot(named: "Landscape recipe detail loading")
  }

  func testRotationPreservesDraftWhileSettingsIsPresented() {
    let app = makeApp(demo: true, draft: "spinach")
    XCUIDevice.shared.orientation = .portrait
    app.launch()

    let input = app.textFields["ingredient-input"]
    XCTAssertTrue(input.waitForExistence(timeout: 8))
    XCTAssertEqual(input.value as? String, "spinach")
    app.buttons["open-settings"].tap()
    XCTAssertTrue(app.otherElements["settings-sheet"].waitForExistence(timeout: 3))

    XCUIDevice.shared.orientation = .landscapeLeft
    XCTAssertTrue(app.otherElements["settings-sheet"].waitForExistence(timeout: 3))
    keepScreenshot(named: "Settings - landscape")
    app.buttons["完成"].tap()
    let rotatedInput = app.textFields["ingredient-input"]
    XCTAssertTrue(rotatedInput.waitForExistence(timeout: 3))
    XCTAssertEqual(rotatedInput.value as? String, "spinach")
  }

  private func markProductRecordingReady(_ shot: Int) {
    let marker = URL(fileURLWithPath: "/tmp/murphy-product-shot-\(shot)-ready")
    let token = "\(Date().timeIntervalSince1970)"
    try? Data(token.utf8).write(to: marker, options: .atomic)
  }

  private func waitForProductRecording() {
    Thread.sleep(forTimeInterval: 8)
  }

  private func revealRecipeCards(in app: XCUIApplication) {
    let chat = app.otherElements["chat-column"]
    let recipe = app.buttons["recipe-ui-demo-recipe"]
    for _ in 0..<4 where !recipe.isHittable {
      chat.swipeUp()
    }
    XCTAssertTrue(recipe.waitForExistence(timeout: 3))
  }

  private func recordProductShot(_ shot: Int) {
    let app = makeApp(demo: true)
    XCUIDevice.shared.orientation = .landscapeLeft
    app.launch()

    let chat = app.otherElements["chat-column"]
    XCTAssertTrue(chat.waitForExistence(timeout: 8))
    XCTAssertTrue(app.buttons["recipe-ui-demo-recipe"].waitForExistence(timeout: 8))

    switch shot {
    case 1:
      let attachment = app.buttons["add-attachment"]
      XCTAssertTrue(attachment.exists)
      attachment.tap()
      markProductRecordingReady(shot)
      waitForProductRecording()

    case 2:
      let confirmationTitle = app.staticTexts["确认食材"]
      for _ in 0..<5 where !confirmationTitle.isHittable {
        chat.swipeDown()
      }
      XCTAssertTrue(confirmationTitle.waitForExistence(timeout: 3))
      markProductRecordingReady(shot)
      waitForProductRecording()

    case 3:
      revealRecipeCards(in: app)
      let tomato = app.buttons["recipe-ingredient-番茄"].firstMatch
      XCTAssertTrue(tomato.isHittable)
      tomato.tap()
      let sheet = app.otherElements["ingredient-knowledge-sheet"]
      XCTAssertTrue(sheet.waitForExistence(timeout: 3))
      markProductRecordingReady(shot)
      Thread.sleep(forTimeInterval: 2)
      sheet.swipeUp()
      Thread.sleep(forTimeInterval: 6)

    case 4:
      revealRecipeCards(in: app)
      markProductRecordingReady(shot)
      waitForProductRecording()

    case 5:
      revealRecipeCards(in: app)
      let recipe = app.buttons["recipe-ui-demo-recipe"]
      XCTAssertTrue(recipe.isHittable)
      recipe.tap()
      XCTAssertTrue(app.staticTexts["洗切番茄"].waitForExistence(timeout: 3))
      markProductRecordingReady(shot)
      Thread.sleep(forTimeInterval: 2)
      chat.swipeUp()
      Thread.sleep(forTimeInterval: 6)

    case 6:
      revealRecipeCards(in: app)
      let learnName = app.buttons["识字"].firstMatch
      XCTAssertTrue(learnName.waitForExistence(timeout: 3))
      XCTAssertTrue(learnName.isHittable)
      learnName.tap()
      XCTAssertTrue(app.staticTexts["番"].waitForExistence(timeout: 3))
      markProductRecordingReady(shot)
      waitForProductRecording()

    case 7:
      revealRecipeCards(in: app)
      let video = app.descendants(matching: .any)["recipe-video-ui-demo-recipe"]
      XCTAssertTrue(video.isHittable)
      video.tap()
      XCTAssertTrue(app.navigationBars["番茄炒蛋"].waitForExistence(timeout: 5))
      let centerPlay = app.buttons["video-center-play"]
      XCTAssertTrue(centerPlay.waitForExistence(timeout: 15))
      app.buttons["video-mute"].tap()
      app.buttons["video-speed"].tap()
      XCTAssertTrue(app.buttons["1.5×"].waitForExistence(timeout: 2))
      app.buttons["1.5×"].tap()
      markProductRecordingReady(shot)
      Thread.sleep(forTimeInterval: 1)
      centerPlay.tap()
      Thread.sleep(forTimeInterval: 7)

    default:
      XCTFail("Unsupported product recording shot: \(shot)")
    }
  }

  func testRecordProductShot01() { recordProductShot(1) }
  func testRecordProductShot02() { recordProductShot(2) }
  func testRecordProductShot03() { recordProductShot(3) }
  func testRecordProductShot04() { recordProductShot(4) }
  func testRecordProductShot05() { recordProductShot(5) }
  func testRecordProductShot06() { recordProductShot(6) }
  func testRecordProductShot07() { recordProductShot(7) }
}
