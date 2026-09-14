import Foundation
import MurphyCore

enum RecipePronunciation {
  struct Character: Identifiable {
    let index: Int
    let character: String
    let pinyin: String
    let strokes: Int?
    let structure: String?
    let hint: String?

    var id: Int { index }
  }

  static func pinyin(for recipe: RecipeSummary) -> String? {
    if let provided = recipe.namePinyin?.trimmingCharacters(in: .whitespacesAndNewlines),
      !provided.isEmpty
    {
      return provided
    }
    let generated = recipe.name.applyingTransform(.toLatin, reverse: false)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return generated?.isEmpty == false ? generated : nil
  }

  static func characters(for recipe: RecipeSummary) -> [Character] {
    if let provided = recipe.nameLearning?.characters, !provided.isEmpty {
      return provided.enumerated().map { index, item in
        Character(
          index: index,
          character: item.character,
          pinyin: item.pinyin,
          strokes: item.strokes,
          structure: item.structure,
          hint: item.hint
        )
      }
    }

    return recipe.name.enumerated().map { index, character in
      let value = String(character)
      let pinyin = value.applyingTransform(.toLatin, reverse: false) ?? ""
      return Character(
        index: index,
        character: value,
        pinyin: pinyin,
        strokes: nil,
        structure: nil,
        hint: nil
      )
    }
  }
}
