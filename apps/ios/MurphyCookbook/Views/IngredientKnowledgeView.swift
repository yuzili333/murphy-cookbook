import MurphyCore
import SwiftUI

struct IngredientKnowledgeView: View {
  let model: AppModel
  let ingredient: Ingredient
  @Environment(\.dismiss) private var dismiss

  private var knowledge: IngredientKnowledge? {
    model.ingredientKnowledge[ingredient.name]
  }

  var body: some View {
    NavigationStack {
      Group {
        if let knowledge {
          List {
            Section(model.text("营养价值", "Nutrition")) {
              ForEach(knowledge.nutritionValues, id: \.self) { value in
                Label(value, systemImage: "heart.text.square")
              }
            }
            Section(model.text("产地与产期", "Origin & Season")) {
              knowledgeRow(
                title: model.text("常见产地", "Common origins"),
                value: knowledge.origin,
                symbol: "map"
              )
              if let season = knowledge.seasonalAvailability, !season.isEmpty {
                knowledgeRow(
                  title: model.text("产期节气", "Season"),
                  value: season,
                  symbol: "calendar"
                )
              }
              knowledgeRow(
                title: model.text("生长环境", "Growing climate"),
                value: knowledge.growingClimate,
                symbol: "sun.max"
              )
            }
            Section(model.text("小厨师知识", "For Young Cooks")) {
              knowledgeRow(
                title: model.text("适合搭配", "Good pairings"),
                value: knowledge.bestPairings.joined(separator: model.isEnglish ? ", " : "、"),
                symbol: "fork.knife"
              )
              knowledgeRow(
                title: model.text("有趣知识", "Fun fact"),
                value: knowledge.kidFact,
                symbol: "lightbulb"
              )
              knowledgeRow(
                title: model.text("安全提醒", "Safety"),
                value: knowledge.safetyNote,
                symbol: "shield.checkered"
              )
            }
          }
          .listStyle(.insetGrouped)
          .scrollContentBackground(.hidden)
          .background(MurphyTheme.background)
        } else {
          VStack(spacing: 14) {
            ProgressView()
            Text(model.text("正在查询食材百科…", "Loading ingredient information…"))
              .foregroundStyle(.secondary)
            if model.errorMessage != nil {
              Button(model.text("重试", "Retry")) {
                Task { await model.loadKnowledge(for: ingredient, force: true) }
              }
              .buttonStyle(.bordered)
            }
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
      .navigationTitle(ingredient.name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button(model.text("完成", "Done")) { dismiss() }
        }
      }
    }
    .task(id: ingredient.id) {
      if knowledge == nil {
        await model.loadKnowledge(for: ingredient)
      }
    }
    .accessibilityIdentifier("ingredient-knowledge-sheet")
    .tint(MurphyTheme.primary)
  }

  private func knowledgeRow(title: String, value: String, symbol: String) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Label(title, systemImage: symbol)
        .font(.subheadline.weight(.semibold))
      Text(value)
        .font(.callout)
        .foregroundStyle(.secondary)
    }
    .padding(.vertical, 3)
  }
}
