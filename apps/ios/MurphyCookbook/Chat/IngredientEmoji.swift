import CoreText
import Foundation
import MurphyCore
import SwiftUI
import UIKit

enum IngredientEmoji {
  static func symbol(for ingredient: Ingredient) -> String? {
    let candidates = [ingredient.normalizedName, ingredient.name]
      .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
    for candidate in candidates {
      if let symbol = IngredientEmojiCatalog.symbols[candidate] { return symbol }
    }
    return nil
  }

  static func displaySymbol(for ingredient: Ingredient) -> String? {
    guard NativeEmojiSupport.isAvailable else { return nil }
    return symbol(for: ingredient)
  }

  static func displaySymbol(forName name: String) -> String? {
    displaySymbol(for: Ingredient(name: name))
  }

  static func symbol(forName name: String) -> String? {
    symbol(for: Ingredient(name: name))
  }

  static var presetCount: Int { IngredientEmojiCatalog.symbols.count }
}

struct IngredientEmojiName: View {
  let name: String

  var body: some View {
    HStack(spacing: 5) {
      if let emoji = IngredientEmoji.displaySymbol(forName: name) {
        Text(emoji)
          .accessibilityHidden(true)
      }
      Text(name)
    }
  }
}

private enum NativeEmojiSupport {
  static let isAvailable: Bool = {
    ["AppleColorEmoji", ".AppleColorEmojiUI"].contains { name in
      let requested = CTFontDescriptorCreateWithNameAndSize(name as CFString, 17)
      let font = CTFontCreateWithFontDescriptor(requested, 17, nil)
      guard (CTFontCopyPostScriptName(font) as String)
        .localizedCaseInsensitiveContains("emoji")
      else {
        return false
      }

      // Some Simulator/runtime combinations advertise AppleColorEmoji while the
      // backing font is unavailable. SwiftUI then renders a missing-glyph box.
      // Requiring a readable font keeps the catalog fail-closed: supported emoji
      // are shown on a real device, otherwise the ingredient name stands alone.
      guard let url = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL else {
        return false
      }
      return FileManager.default.fileExists(atPath: url.path)
    }
  }()
}
