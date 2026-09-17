import MurphyCore
import XCTest

@testable import MurphyCookbook

final class ExyteMessageAdapterTests: XCTestCase {
  func testMapsStableIdentityRoleImageAndStreamingState() throws {
    let domain = ChatMessage(
      id: "message-stable",
      role: .user,
      text: "番茄",
      createdAt: Date(timeIntervalSince1970: 42),
      imageAssetID: "images/tomato.jpg",
      deliveryState: .streaming
    )

    let message = ExyteMessageAdapter.message(from: domain)

    XCTAssertEqual(message.id, domain.id)
    XCTAssertEqual(message.text, "番茄")
    XCTAssertTrue(message.user.isCurrentUser)
    XCTAssertEqual(message.user.name, "嘉宝")
    XCTAssertEqual(message.status, .sending)
    XCTAssertEqual(message.customData["murphy-role"] as? String, "user")
    XCTAssertEqual(
      message.customData["murphy-image-asset-id"] as? String,
      "images/tomato.jpg"
    )
    XCTAssertEqual(message.customData["murphy-delivery-state"] as? String, "streaming")

    let englishMessage = ExyteMessageAdapter.message(from: domain, currentUserName: "Jiabo")
    XCTAssertEqual(englishMessage.user.name, "Jiabo")
  }

  func testMapsAssistantFailureAsDeliveredCustomContent() {
    let domain = ChatMessage(
      id: "assistant-failed",
      role: .assistant,
      text: "部分内容",
      deliveryState: .failed
    )

    let message = ExyteMessageAdapter.message(from: domain)

    XCTAssertFalse(message.user.isCurrentUser)
    XCTAssertEqual(message.status, .sent)
    XCTAssertEqual(message.customData["murphy-delivery-state"] as? String, "failed")
  }

  func testIngredientEmojiUsesExactKnownMatchAndHidesUnknownIngredient() {
    XCTAssertEqual(IngredientEmoji.symbol(for: Ingredient(name: "番茄")), "🍅")
    XCTAssertEqual(
      IngredientEmoji.symbol(for: Ingredient(name: "西红柿", normalizedName: "番茄")),
      "🍅"
    )
    XCTAssertNil(IngredientEmoji.symbol(for: Ingredient(name: "神秘食材")))
    XCTAssertGreaterThanOrEqual(IngredientEmoji.presetCount, 500)
    XCTAssertEqual(IngredientEmoji.symbol(for: Ingredient(name: "南瓜")), "🎃")
    XCTAssertEqual(IngredientEmoji.symbol(for: Ingredient(name: "白菜")), "🥬")
    XCTAssertEqual(IngredientEmoji.symbol(for: Ingredient(name: "芹菜")), "🥬")
    XCTAssertEqual(IngredientEmoji.symbol(for: Ingredient(name: "莴苣")), "🥬")
    XCTAssertEqual(IngredientEmoji.symbol(for: Ingredient(name: "土豆")), "🥔")
    XCTAssertEqual(IngredientEmoji.symbol(for: Ingredient(name: "丝瓜")), "🥒")
    XCTAssertEqual(IngredientEmoji.symbol(for: Ingredient(name: "洋葱")), "🧅")
    XCTAssertEqual(IngredientEmoji.symbol(forName: "南瓜"), "🎃")
    XCTAssertEqual(IngredientEmoji.symbol(forName: "番茄"), "🍅")
    XCTAssertNil(IngredientEmoji.symbol(forName: "未知食材"))
  }

  func testRecipeMetadataUsesLocalizedModelValues() {
    XCTAssertEqual(RecipeMetadataFormatter.difficulty("easy", isEnglish: false), "简单")
    XCTAssertEqual(RecipeMetadataFormatter.difficulty("medium", isEnglish: false), "中等")
    XCTAssertEqual(RecipeMetadataFormatter.difficulty("hard", isEnglish: false), "挑战")
    XCTAssertEqual(RecipeMetadataFormatter.difficulty("medium", isEnglish: true), "Medium")
  }

  func testRecipePronunciationFallsBackToIOSMandarinTransliteration() {
    let recipe = RecipeSummary(id: "fallback", name: "番茄炒蛋")
    let pinyin = RecipePronunciation.pinyin(for: recipe)
    XCTAssertNotNil(pinyin)
    XCTAssertTrue(pinyin?.localizedCaseInsensitiveContains("fan") == true || pinyin?.contains("fān") == true)
    XCTAssertEqual(RecipePronunciation.characters(for: recipe).count, 4)
  }

  func testSeasonalIngredientPaletteUsesIngredientColorFamilies() {
    XCTAssertEqual(SeasonalIngredientPalette.tone(for: "南瓜"), .orange)
    XCTAssertEqual(SeasonalIngredientPalette.tone(for: "莲藕"), .beige)
    XCTAssertEqual(SeasonalIngredientPalette.tone(for: "苹果"), .red)
    XCTAssertEqual(SeasonalIngredientPalette.tone(for: "菠菜"), .green)
    XCTAssertEqual(SeasonalIngredientPalette.tone(for: "未知食材"), .teal)
  }
}
