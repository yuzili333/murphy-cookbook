import SwiftUI

enum SeasonalIngredientTone: String, CaseIterable {
  case red
  case orange
  case yellow
  case green
  case purple
  case beige
  case brown
  case teal

  var color: Color {
    switch self {
    case .red: MurphyTheme.jam
    case .orange: MurphyTheme.pumpkin
    case .yellow: MurphyTheme.vegetableYellow
    case .green: MurphyTheme.herb
    case .purple: MurphyTheme.vegetablePurple
    case .beige: MurphyTheme.rootBeige
    case .brown: MurphyTheme.mushroomBrown
    case .teal: MurphyTheme.vegetableTeal
    }
  }
}

enum SeasonalIngredientPalette {
  private static let matches: [(SeasonalIngredientTone, [String])] = [
    (.red, ["番茄", "西红柿", "苹果", "草莓", "红椒", "樱桃", "山楂"]),
    (.orange, ["南瓜", "胡萝卜", "橙", "橘", "柿子", "木瓜"]),
    (.yellow, ["玉米", "香蕉", "土豆", "马铃薯", "姜", "柠檬", "菠萝"]),
    (.green, ["青菜", "白菜", "菠菜", "生菜", "西兰花", "黄瓜", "豆", "芹菜", "香菜", "葱", "秋葵"]),
    (.purple, ["茄子", "葡萄", "紫薯", "紫甘蓝", "洋葱"]),
    (.beige, ["莲藕", "山药", "竹笋", "百合", "芋头"]),
    (.brown, ["蘑菇", "香菇", "口蘑", "木耳", "板栗"]),
  ]

  static func tone(for ingredientName: String) -> SeasonalIngredientTone {
    let normalized = ingredientName
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
    return matches.first { match in
      match.1.contains { normalized.contains($0.lowercased()) }
    }?.0 ?? .teal
  }
}
