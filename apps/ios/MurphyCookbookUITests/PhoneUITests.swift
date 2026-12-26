import XCTest

@MainActor
final class PhoneUITests: XCTestCase {
  private func launch(welcome: Bool = false) throws -> XCUIApplication {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "iPhone tab interface")
    let app = XCUIApplication()
    app.launchArguments = [
      "-phone-ui-tests", "-offline", "-AppleLanguages", "(en)",
    ]
    if welcome { app.launchArguments.append("-phone-welcome") }
    XCUIDevice.shared.orientation = .portrait
    app.launch()
    if welcome {
      XCTAssertTrue(app.staticTexts["What do you love eating?"].waitForExistence(timeout: 10))
    } else {
      XCTAssertTrue(app.buttons["feed-pastaDish"].waitForExistence(timeout: 10))
    }
    return app
  }

  private func capture(_ name: String) {
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }

  func testBrowseAndSave() throws {
    let app = try launch()
    capture("Home")
    app.buttons["save-murphy.pastaDish"].firstMatch.tap()
    app.buttons["tab-cookbooks"].tap()
    XCTAssertTrue(app.staticTexts["Murphy’s Cookbook"].waitForExistence(timeout: 4))
    XCTAssertTrue(app.buttons["save-murphy.pastaDish"].waitForExistence(timeout: 3))
    capture("Cookbooks")
    app.buttons["save-murphy.pastaDish"].firstMatch.tap()
    XCTAssertTrue(
      app.staticTexts["Tap a heart to save your first recipe."].waitForExistence(timeout: 4))
    capture("EmptyBook")
    app.buttons["tab-chat"].tap()
    XCTAssertTrue(app.buttons["chat-attach"].waitForExistence(timeout: 4))
    capture("Chat")
    app.buttons["chat-dinner"].tap()
    XCTAssertTrue(app.staticTexts["Here’s what we can make offline."].waitForExistence(timeout: 4))
    capture("Offline cards")
    app.buttons["chat-new"].tap()
    app.buttons["chat-history"].tap()
    let previous = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH 'chat-thread-' AND label CONTAINS '15-minute'")
    ).firstMatch
    XCTAssertTrue(previous.waitForExistence(timeout: 5))
    capture("Chat history")
    previous.tap()
    XCTAssertTrue(app.staticTexts["Here’s what we can make offline."].waitForExistence(timeout: 4))
  }

  private func send(_ message: String, app: XCUIApplication) {
    let input = app.descendants(matching: .any)["chat-input"].firstMatch
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    input.tap()
    input.typeText(message)
    app.buttons["chat-send"].tap()
  }

  func testEnglishChatAndProfile() throws {
    let app = try launch()
    XCTAssertFalse(app.buttons["Scan ingredients"].exists)
    app.buttons["My kitchen"].tap()
    XCTAssertTrue(app.buttons["phone-language"].waitForExistence(timeout: 4))
    capture("Settings")
    app.buttons["Done"].tap()
    app.buttons["tab-chat"].tap()
    send("salmon", app: app)
    XCTAssertTrue(app.buttons["save-murphy.bagelDish"].waitForExistence(timeout: 4))
    XCTAssertFalse(app.buttons["save-murphy.pastaDish"].exists)
  }

  func testShoppingAndAsk() throws {
    let app = try launch()
    app.buttons["feed-pastaDish"].firstMatch.tap()
    XCTAssertTrue(app.buttons["servings-increase"].waitForExistence(timeout: 5))
    app.buttons["servings-increase"].tap()
    app.buttons["add-to-shopping"].tap()
    app.buttons["ask-recipe"].tap()
    XCTAssertTrue(
      app.buttons["chat-input"].exists || app.buttons["chat-mic"].waitForExistence(timeout: 5))
    capture("Recipe context")
    app.buttons["tab-cookbooks"].tap()
    app.buttons["Shopping"].firstMatch.tap()
    XCTAssertTrue(app.buttons["shopping-share"].waitForExistence(timeout: 5))
    capture("Shopping")
  }

  func testChatDirectionsPreviewAndInlineHelp() throws {
    let app = try launch()
    app.buttons["tab-chat"].tap()
    send("How do I make Golden Tofu Bowls?", app: app)
    let next = app.buttons["preview-next"].firstMatch
    XCTAssertTrue(next.waitForExistence(timeout: 5))
    next.tap()
    XCTAssertTrue(app.staticTexts["Step 2 of 3"].waitForExistence(timeout: 3))
    capture("Chat steps")
    app.buttons["chat-start"].tap()
    let adult = app.buttons["A grown-up is here"]
    XCTAssertTrue(app.buttons["Next step"].waitForExistence(timeout: 6))
    XCTAssertFalse(adult.exists)
    app.swipeLeft()
    XCTAssertTrue(app.staticTexts["Step 2 of 3"].waitForExistence(timeout: 4))
    XCTAssertTrue(app.descendants(matching: .any)["adult-instruction"].firstMatch.exists)
    XCTAssertFalse(adult.exists)
    capture("Tofu in pan")
    app.buttons["Next step"].tap()
    XCTAssertTrue(app.staticTexts["Step 3 of 3"].waitForExistence(timeout: 4))
    XCTAssertFalse(adult.exists)
    XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 4))
    app.buttons["Finish"].tap()
    XCTAssertTrue(app.buttons["Love it"].waitForExistence(timeout: 4))
    app.buttons["Love it"].tap()
    capture("Tofu feedback")
    app.buttons["Back to Chat"].tap()
    XCTAssertTrue(next.waitForExistence(timeout: 5))
  }

  func testSwipePreviewAndResumeTimer() throws {
    let app = try launch()
    app.buttons["tab-chat"].tap()
    send("How do I make Banana Cinnamon Oats?", app: app)
    let first = app.staticTexts["Step 1 of 2"].firstMatch
    XCTAssertTrue(first.waitForExistence(timeout: 5))
    first.swipeLeft()
    XCTAssertTrue(app.staticTexts["Step 2 of 2"].waitForExistence(timeout: 4))
    app.buttons["chat-start"].tap()
    let adult = app.buttons["A grown-up is here"]
    XCTAssertFalse(adult.exists)
    let start = app.buttons["Start 5 min timer"]
    XCTAssertTrue(start.waitForExistence(timeout: 4))
    start.tap()
    let running = app.buttons.matching(NSPredicate(format: "label ENDSWITH '· Cancel'")).firstMatch
    XCTAssertTrue(running.waitForExistence(timeout: 4))
    let initial = running.label
    app.buttons["Pause"].tap()
    let resume = app.buttons["Continue cooking"].firstMatch
    XCTAssertTrue(resume.waitForExistence(timeout: 5))
    resume.tap()
    XCTAssertFalse(adult.exists)
    XCTAssertTrue(running.waitForExistence(timeout: 4))
    XCTAssertNotEqual(running.label, initial)
    capture("Timer resumed")
    running.tap()
    XCTAssertTrue(start.waitForExistence(timeout: 3))
  }

  func testGuidedCooking() throws {
    let app = try launch()
    app.buttons["feed-pastaDish"].firstMatch.tap()
    let start = app.buttons["Start cooking"]
    XCTAssertTrue(start.waitForExistence(timeout: 5))
    capture("Recipe")
    start.tap()
    let adult = app.buttons["A grown-up is here"]
    XCTAssertFalse(adult.exists)
    XCTAssertTrue(app.buttons["Next step"].waitForExistence(timeout: 4))
    capture("Cooking")
    app.buttons["Next step"].tap()
    XCTAssertTrue(app.staticTexts["Step 2 of 4"].exists)
    app.buttons["Pause"].tap()
    let resume = app.buttons["Continue cooking"]
    XCTAssertTrue(resume.waitForExistence(timeout: 4))
    resume.tap()
    XCTAssertTrue(app.staticTexts["Step 2 of 4"].waitForExistence(timeout: 4))
    for index in 2...4 {
      XCTAssertFalse(adult.exists)
      app.buttons[index == 4 ? "Finish" : "Next step"].tap()
    }
    XCTAssertTrue(app.staticTexts["You did it!"].waitForExistence(timeout: 4))
    capture("Completion")
    app.buttons["Done"].tap()
    XCTAssertTrue(start.waitForExistence(timeout: 4))
    app.navigationBars.buttons.element(boundBy: 0).tap()
    app.buttons["tab-cookbooks"].tap()
    app.buttons["Cooked"].firstMatch.tap()
    XCTAssertTrue(app.buttons["save-murphy.pastaDish"].firstMatch.waitForExistence(timeout: 5))
    app.buttons["Awards"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["My first recipe"].waitForExistence(timeout: 4))
    app.swipeUp()
    capture("Awards")
  }

  func testFirstRunAndFoodExclusions() throws {
    let app = try launch(welcome: true)
    capture("Onboarding")
    app.buttons["Breakfast"].tap()
    app.buttons["Continue"].tap()
    XCTAssertTrue(app.staticTexts["Anything to avoid?"].waitForExistence(timeout: 4))
    app.switches["Milk"].firstMatch.tap()
    capture("Avoid")
    app.buttons["Continue"].tap()
    app.buttons["Explore recipes"].tap()
    XCTAssertTrue(app.buttons["tab-chat"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["feed-pastaDish"].exists)
    app.buttons["tab-chat"].tap()
    send("tomato", app: app)
    XCTAssertTrue(app.staticTexts["Here’s what we can make offline."].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["save-murphy.pastaDish"].exists)
    capture("Filtered")
  }
}

extension PhoneUITests {
  func testSwitchToChineseAndBrowseOffline() throws {
    let app = try launch()
    app.buttons["My kitchen"].tap()
    app.buttons["phone-language"].tap()
    app.buttons["简体中文"].firstMatch.tap()
    XCTAssertTrue(app.buttons["完成"].waitForExistence(timeout: 5))
    app.buttons["完成"].tap()
    XCTAssertTrue(app.buttons["tab-chat"].waitForExistence(timeout: 5))
    XCTAssertEqual(app.buttons["feed-pastaDish"].firstMatch.label, "奶油番茄鸡肉意面")
    capture("Chinese Home")
    app.buttons["tab-chat"].tap()
    send("tomato", app: app)
    XCTAssertTrue(app.buttons["save-murphy.pastaDish"].firstMatch.waitForExistence(timeout: 5))
    capture("Chinese Chat")
    app.buttons["directions-murphy.pastaDish"].firstMatch.tap()
    XCTAssertTrue(app.buttons["preview-next"].firstMatch.waitForExistence(timeout: 4))
    app.buttons["preview-next"].firstMatch.tap()
    capture("Chinese preview")
    app.buttons["chat-start"].tap()
    XCTAssertTrue(app.buttons["下一步"].waitForExistence(timeout: 4))
    XCTAssertFalse(app.buttons["大人已到场"].exists)
    capture("Chinese cooking")
  }
}

extension PhoneUITests {
  func testUnavailableServerOffersRetryAndLocalRecipes() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "iPhone tab interface")
    let app = XCUIApplication()
    app.launchArguments = [
      "-phone-ui-tests", "-murphy.testEndpoint", "http://127.0.0.1:1/api/v1",
      "-AppleLanguages", "(en)",
    ]
    app.launch()
    app.buttons["tab-chat"].tap()
    send("tomato", app: app)
    XCTAssertTrue(app.buttons["Try again"].firstMatch.waitForExistence(timeout: 12))
    app.buttons["Try again"].firstMatch.tap()
    XCTAssertTrue(app.buttons["Browse offline"].firstMatch.waitForExistence(timeout: 12))
    app.buttons["Browse offline"].firstMatch.tap()
    XCTAssertTrue(app.buttons["save-murphy.pastaDish"].firstMatch.waitForExistence(timeout: 5))
    capture("Local recipes after connection failure")
  }

  func testSlowReplyCanSwitchOffline() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "iPhone tab interface")
    guard let endpoint = ProcessInfo.processInfo.environment["MURPHY_PROGRESS_FIXTURE"],
      URL(string: endpoint)?.host == "127.0.0.1"
    else { throw XCTSkip("Requires local delay fixture") }
    let app = XCUIApplication()
    app.launchArguments = [
      "-phone-ui-tests", "-murphy.testEndpoint", endpoint, "-AppleLanguages", "(en)",
    ]
    app.launch()
    app.buttons["tab-chat"].tap()
    send("tomato", app: app)
    let progress = app.buttons["progress-active"].firstMatch
    XCTAssertTrue(progress.waitForExistence(timeout: 4))
    progress.tap()
    let offline = app.buttons["progress-offline"]
    XCTAssertFalse(offline.exists)
    XCTAssertTrue(
      app.staticTexts["I have an idea for your tomatoes."].waitForExistence(timeout: 10))
    XCTAssertTrue(progress.exists)
    XCTAssertTrue(app.descendants(matching: .any)["progress-stages"].firstMatch.exists)
    let clock = app.buttons.matching(
      NSPredicate(format: "identifier == 'progress-active' AND label MATCHES '.*[0-9]+s.*'")
    ).firstMatch
    XCTAssertTrue(clock.waitForExistence(timeout: 6))
    capture("Reply in progress")
    XCTAssertTrue(offline.waitForExistence(timeout: 23))
    capture("Waiting twenty seconds")
    offline.tap()
    XCTAssertTrue(app.buttons["save-murphy.pastaDish"].firstMatch.waitForExistence(timeout: 6))
    XCTAssertFalse(progress.exists)
    XCTAssertFalse(offline.exists)
  }

  func testLiveCatalogReuse() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "iPhone tab interface")
    guard let endpoint = ProcessInfo.processInfo.environment["MURPHY_LIVE_URL"] else {
      throw XCTSkip("Live endpoint disabled")
    }
    let app = XCUIApplication()
    app.launchArguments = [
      "-phone-ui-tests", "-murphy.testEndpoint", endpoint, "-AppleLanguages", "(en)",
    ]
    app.launch()
    app.buttons["tab-chat"].tap()
    send("I have broccoli, chicken and rice. Recommend one matching dish.", app: app)
    let directions = app.buttons["directions-murphy.riceDish"].firstMatch
    XCTAssertTrue(directions.waitForExistence(timeout: 90))
    XCTAssertTrue(directions.wait(for: \.isEnabled, toEqual: true, timeout: 20))
    let summary = app.buttons["progress-complete"].firstMatch
    XCTAssertTrue(summary.waitForExistence(timeout: 4))
    capture("Online local card")
    summary.tap()
    XCTAssertTrue(
      app.descendants(matching: .any)["progress-stages"].firstMatch.waitForExistence(timeout: 4))
    capture("Completed timeline")
    summary.tap()
    directions.tap()
    XCTAssertTrue(app.buttons["preview-next"].firstMatch.waitForExistence(timeout: 5))
    capture("Online local preview")
    app.buttons["chat-start"].tap()
    XCTAssertTrue(app.buttons["Next step"].waitForExistence(timeout: 6))
    XCTAssertFalse(app.buttons["A grown-up is here"].exists)
    capture("Online local cooking")
  }

  func testLiveChatAndCook() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "iPhone tab interface")
    guard let endpoint = ProcessInfo.processInfo.environment["MURPHY_LIVE_URL"] else {
      throw XCTSkip("Live endpoint disabled")
    }
    let app = XCUIApplication()
    app.launchArguments = [
      "-phone-ui-tests", "-murphy.testEndpoint", endpoint, "-AppleLanguages", "(en)",
    ]
    app.launch()
    app.buttons["tab-chat"].tap()
    send("Invent one original tomato and lentil soup, not a catalog recipe", app: app)
    let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'open-recipe_gen_'"))
      .firstMatch
    guard row.waitForExistence(timeout: 110) else {
      XCTFail("Missing streamed recipe")
      return
    }
    capture("Online recipes")
    let directions = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH 'directions-recipe_gen_'")
    ).firstMatch
    XCTAssertTrue(directions.wait(for: \.isEnabled, toEqual: true, timeout: 110))
    directions.tap()
    guard app.buttons["preview-next"].waitForExistence(timeout: 110) else {
      capture("Online steps unavailable")
      XCTFail("Missing Chat directions")
      return
    }
    capture("Online Chat steps")
    app.buttons["View recipe"].firstMatch.tap()
    let start = app.buttons["Start cooking"].firstMatch
    guard start.waitForExistence(timeout: 110) else {
      XCTFail("Missing generated steps")
      return
    }
    capture("Online directions")
    start.tap()
    let adult = app.buttons["A grown-up is here"].firstMatch
    XCTAssertFalse(adult.exists)
    let ask = app.buttons["Ask Murphy"].firstMatch
    XCTAssertTrue(ask.waitForExistence(timeout: 6))
    ask.tap()
    XCTAssertTrue(app.navigationBars["Ask Murphy"].waitForExistence(timeout: 4))
    let question = app.descendants(matching: .any)["step-question"].firstMatch
    question.tap()
    question.typeText("How can I help with this step?")
    app.buttons["Send"].tap()
    guard app.buttons["Read aloud"].waitForExistence(timeout: 100) else {
      XCTFail("No answer for the current step")
      return
    }
    capture("Online step answer")
    app.buttons["Done"].tap()
    app.buttons["Pause"].tap()
    app.buttons["Continue cooking"].tap()
    for _ in 0..<12 {
      XCTAssertFalse(adult.exists)
      XCTAssertTrue(ask.waitForExistence(timeout: 5))
      let finish = app.buttons["Finish"].firstMatch
      if finish.exists {
        finish.tap()
        break
      }
      app.buttons["Next step"].tap()
    }
    XCTAssertTrue(app.staticTexts["You did it!"].waitForExistence(timeout: 5))
    app.buttons["Love it"].tap()
    XCTAssertTrue(app.staticTexts["cooking-feedback"].waitForExistence(timeout: 100))
    capture("Online cooking feedback")
    app.buttons["Back to Chat"].tap()
    XCTAssertTrue(app.buttons["preview-next"].firstMatch.waitForExistence(timeout: 5))
  }
}
extension PhoneUITests {
  func testHomePaging() throws {
    let app = try launch()
    let rail = app.scrollViews["rail-Ready in 20 minutes"]
    let cards = rail.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'open-'"))
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
    let first = cards.firstMatch
    XCTAssertEqual(first.identifier, "open-murphy.pastaDish")
    let frame = first.frame
    func checkRail() {
      XCTAssertEqual(first.identifier, "open-murphy.pastaDish")
      XCTAssertEqual(first.frame.minX, frame.minX, accuracy: 1)
      XCTAssertEqual(first.frame.minY, frame.minY, accuracy: 1)
    }
    capture("Before rotation")
    let second = app.buttons["hero-page-2"]
    XCTAssertTrue(app.buttons["hero-page-5"].exists)
    XCTAssertTrue(second.wait(for: \.isSelected, toEqual: true, timeout: 10))
    checkRail()
    capture("Auto rotation")
    app.buttons["hero-page-1"].tap()
    checkRail()
    second.tap()
    XCTAssertTrue(second.isSelected)
    capture("Next dish")
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.36))
      .press(
        forDuration: 0.05,
        thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.36)))
    XCTAssertTrue(app.buttons["hero-page-3"].isSelected)
    checkRail()
    capture("After swipe")
    app.swipeUp()
    XCTAssertTrue(app.buttons["My kitchen"].isHittable)
    capture("Scrolled home")
  }
}

extension PhoneUITests {
  func testOfflineServingCardOpensAndShops() throws {
    let app = try launch()
    app.buttons["feed-pastaDish"].firstMatch.tap()
    app.buttons["servings-increase"].tap()
    app.buttons["ask-recipe"].tap()
    app.buttons["Users"].tap()
    let result = app.buttons["open-murphy.pastaDish"].firstMatch
    XCTAssertTrue(result.waitForExistence(timeout: 5))
    capture("Offline four servings")
    result.tap()
    XCTAssertEqual(app.staticTexts["recipe-servings"].firstMatch.label, "4 servings")
    app.buttons["ask-recipe"].tap()
    app.buttons["CookingPot"].tap()
    XCTAssertTrue(
      app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'regular tomatoes'"))
        .firstMatch.waitForExistence(timeout: 5))
    send("Add to my shopping list", app: app)
    let confirm = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Add to shopping ·'"))
      .firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 5))
    XCTAssertTrue(confirm.label.contains("4 servings"))
    confirm.tap()
    app.buttons["tab-cookbooks"].tap()
    app.buttons["Shopping"].firstMatch.tap()
    XCTAssertTrue(app.buttons["shopping-share"].waitForExistence(timeout: 5))
    capture("Shopping for four")
  }

  func testLiveChineseServingShortcut() throws {
    try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "iPhone tab interface")
    guard let endpoint = ProcessInfo.processInfo.environment["MURPHY_LIVE_URL"],
      URL(string: endpoint)?.host == "127.0.0.1"
    else { throw XCTSkip("Requires local Murphy 3 API") }
    let app = XCUIApplication()
    app.launchArguments = [
      "-phone-ui-tests", "-murphy.testEndpoint", endpoint, "-AppleLanguages", "(en)",
    ]
    app.launch()
    app.buttons["My kitchen"].tap()
    app.buttons["phone-language"].tap()
    app.buttons["简体中文"].firstMatch.tap()
    app.buttons["完成"].tap()
    app.buttons["feed-pastaDish"].firstMatch.tap()
    app.buttons["ask-recipe"].tap()
    let shortcut = app.buttons["Users"]
    XCTAssertTrue(shortcut.label.contains("改成四人份"))
    shortcut.tap()
    let result = app.buttons["open-murphy.pastaDish"].firstMatch
    guard result.waitForExistence(timeout: 105) else {
      capture("Serving error")
      XCTFail("Missing serving card")
      return
    }
    let summary = app.buttons["progress-complete"].firstMatch
    XCTAssertTrue(summary.waitForExistence(timeout: 4))
    XCTAssertTrue(summary.label.contains("已完成"))
    capture("Chinese serving card")
    summary.tap()
    XCTAssertTrue(
      app.descendants(matching: .any)["progress-stages"].firstMatch.waitForExistence(timeout: 4))
    capture("Chinese serving timeline")
    summary.tap()
    result.tap()
    XCTAssertEqual(app.staticTexts["recipe-servings"].firstMatch.label, "4 人份")
    capture("Chinese serving detail")
    app.buttons["ask-recipe"].tap()
    app.buttons["List"].tap()
    let confirm = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '加入购物清单 ·'"))
      .firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 105))
    XCTAssertTrue(confirm.label.contains("4 人份"))
    capture("Chinese shopping confirmation")
    app.buttons["取消"].firstMatch.tap()
  }
}
