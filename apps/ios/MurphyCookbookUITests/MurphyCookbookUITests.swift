import XCTest

@MainActor
final class MurphyCookbookUITests: XCTestCase {
  private func makeApp(
    demo: Bool = false,
    slowDetail: Bool = false,
    draft: String? = nil
  ) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-murphy.onboarding-complete", "YES", "-murphy.locale", "zh"]
    if demo { app.launchArguments.append("-ui-testing-agent-demo") }
    if slowDetail { app.launchArguments.append("-ui-testing-slow-detail") }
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
    app.launch()

    let enter = app.buttons["enter-app"]
    XCTAssertTrue(enter.waitForExistence(timeout: 5))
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
    let seasonalIngredient = app.buttons["seasonal-ingredient-南瓜"]
    XCTAssertTrue(seasonalIngredient.exists)
    seasonalIngredient.tap()
    XCTAssertTrue(app.staticTexts["南瓜"].waitForExistence(timeout: 3))
    keepScreenshot(named: "Agent conversation - portrait")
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
    XCTAssertTrue(app.buttons["recipe-ingredient-面条"].exists)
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

    app.buttons["recipe-ingredient-番茄"].tap()
    XCTAssertTrue(app.otherElements["ingredient-knowledge-sheet"].waitForExistence(timeout: 3))
    app.buttons["完成"].tap()

    allElements["recipe-ui-demo-recipe"].tap()
    XCTAssertTrue(app.staticTexts["洗切番茄"].waitForExistence(timeout: 3))
    XCTAssertTrue(allElements["recipe-ui-demo-recipe"].exists)
  }

  func testConversationSupportsTouchDragScrolling() {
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
    let lowerPoint = chat.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.72))
    let upperPoint = chat.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.28))
    lowerPoint.press(forDuration: 0.05, thenDragTo: upperPoint)
    if abs(firstCard.frame.minY - initialY) <= 40 {
      upperPoint.press(forDuration: 0.05, thenDragTo: lowerPoint)
    }

    XCTAssertGreaterThan(
      abs(firstCard.frame.minY - initialY),
      40,
      "The Exyte Chat UITableView should respond to a touch drag."
    )
  }

  func testSettingsApplyImmediatelyAndDismiss() {
    let app = makeApp()
    app.launch()
    XCTAssertTrue(app.buttons["open-settings"].waitForExistence(timeout: 8))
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
    let sidebarButton = app.buttons["Show Sidebar"]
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

    let seasonalIngredient = app.buttons["seasonal-ingredient-南瓜"]
    let input = app.textFields["ingredient-input"]
    XCTAssertTrue(seasonalIngredient.exists)
    XCTAssertTrue(input.exists)
    XCTAssertLessThan(abs(seasonalIngredient.frame.midY - input.frame.midY), 52)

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
}
