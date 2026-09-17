import MurphyCore
import SwiftStreamingMarkdown
import SwiftUI

struct IngredientConfirmationMessageView: View {
  let model: AppModel

  private let columns = [GridItem(.adaptive(minimum: 132), spacing: 8)]

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text(model.text("确认食材", "Confirm Ingredients"))
            .font(.headline)
          Text(model.text("确认后再获取菜谱", "Review before finding recipes"))
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Text("\(model.activeIngredients.count)/10")
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
      }

      LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
        ForEach(model.activeIngredients) { ingredient in
          IngredientToken(model: model, ingredient: ingredient)
        }
      }

      if let name = model.selectedKnowledgeName,
        let knowledge = model.ingredientKnowledge[name]
      {
        IngredientKnowledgeInline(model: model, knowledge: knowledge)
      }

      Button {
        model.recommendRecipes()
      } label: {
        Group {
          if model.isRecommendingRecipes {
            HStack(spacing: 8) {
              ProgressView()
                .tint(.white)
                .accessibilityIdentifier("recommend-recipes-progress")
              Text(model.text("正在推荐…", "Finding Recipes…"))
            }
          } else {
            Label(model.text("推荐菜谱", "Find Recipes"), systemImage: "sparkles")
          }
        }
        .frame(maxWidth: .infinity)
      }
      .buttonStyle(MurphyPrimaryButtonStyle())
      .disabled(
        model.activeIngredients.isEmpty || model.isWorking || model.isRecommendingRecipes
      )
      .accessibilityValue(model.isRecommendingRecipes ? "loading" : "idle")
      .accessibilityIdentifier("recommend-recipes")
    }
    .padding(.top, 4)
  }
}

private struct IngredientToken: View {
  let model: AppModel
  let ingredient: Ingredient

  var body: some View {
    HStack(spacing: 7) {
      Button {
        Task { await model.loadKnowledge(for: ingredient) }
      } label: {
        IngredientItemLabel(name: ingredient.name)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .buttonStyle(.plain)
      .accessibilityHint(model.text("查看食材知识", "Show ingredient notes"))

      Button(role: .destructive) {
        model.removeIngredient(id: ingredient.id)
      } label: {
        Image(systemName: "xmark")
          .font(.caption.bold())
          .frame(width: 44, height: 44)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(model.text("删除 \(ingredient.name)", "Remove \(ingredient.name)"))
    }
    .padding(.leading, 12)
    .padding(.trailing, 2)
    .background(MurphyTheme.softSurface, in: Capsule())
    .overlay {
      Capsule().stroke(MurphyTheme.pageEdge.opacity(0.62), lineWidth: 1)
    }
    .hoverEffect(.highlight)
  }
}

private struct IngredientKnowledgeInline: View {
  let model: AppModel
  let knowledge: IngredientKnowledge

  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      Label(model.text("食材小百科", "Ingredient Notes"), systemImage: "leaf")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(MurphyTheme.herb)
      Text(knowledge.kidFact)
        .font(.callout)
      Label(knowledge.safetyNote, systemImage: "shield.checkered")
        .font(.caption)
        .foregroundStyle(MurphyTheme.honey)
    }
    .padding(12)
    .background(MurphyTheme.softSurface, in: RoundedRectangle(cornerRadius: 14))
    .overlay {
      RoundedRectangle(cornerRadius: 14)
        .stroke(MurphyTheme.pageEdge.opacity(0.55), lineWidth: 1)
    }
  }
}

struct RecipeMessagePanel: View {
  let model: AppModel
  let recipe: RecipeSummary
  let speech: SpeechPlaybackService
  @State private var isExpanded = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Button(action: toggleDetails) {
        RecipeSummaryContent(model: model, recipe: recipe, isExpanded: isExpanded)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("recipe-\(recipe.id)")
      .accessibilityHint(
        model.text("轻点在卡片内生成或收起烹饪步骤", "Show or hide cooking steps in this card")
      )
      .accessibilityValue(
        isExpanded ? model.text("已展开", "Expanded") : model.text("已折叠", "Collapsed"))

      if let ingredients = recipe.ingredients, !ingredients.isEmpty {
        Text(model.text("所需食材", "Ingredients"))
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.secondary)
        RecipeIngredientList(model: model, ingredients: ingredients)
      }

      if isExpanded {
        Rectangle()
          .fill(MurphyTheme.pageEdge.opacity(0.8))
          .frame(maxWidth: .infinity)
          .frame(height: 1)
          .accessibilityHidden(true)
        RecipeDetailSection(model: model, recipe: recipe)
      }

      RecipeActionRow(
        model: model,
        recipe: recipe,
        speech: speech
      )
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .murphyStorybookCard()
    .overlay(alignment: .topTrailing) {
      Image(systemName: "leaf.fill")
        .font(.title3)
        .foregroundStyle(MurphyTheme.herb.opacity(0.25))
        .rotationEffect(.degrees(28))
        .padding(14)
        .accessibilityHidden(true)
    }
    .sensoryFeedback(.selection, trigger: isExpanded)
  }

  private func toggleDetails() {
    isExpanded.toggle()
    if isExpanded, model.recipeDetails[recipe.id] == nil,
      model.recipeDetailStates[recipe.id] != .streaming
    {
      model.loadDetail(for: recipe)
    }
  }
}

private struct RecipeDetailSection: View {
  let model: AppModel
  let recipe: RecipeSummary

  private var state: MessageDeliveryState? {
    model.recipeDetailStates[recipe.id]
  }

  var body: some View {
    Group {
      if let detail = model.recipeDetails[recipe.id] {
        RecipeStepsView(model: model, detail: detail)
      } else {
        switch state {
        case .streaming:
          RecipeDetailLoadingView(model: model, recipeID: recipe.id)
        case .failed:
          partialContent
          retryRow(
            model.text(
              "步骤生成失败，已保留生成内容。",
              "Step generation failed. Partial content was kept."
            ))
        case .cancelled:
          partialContent
          retryRow(model.text("已停止生成步骤。", "Step generation stopped."))
        case .complete:
          if streamingText.isEmpty {
            retryRow(model.text("未收到烹饪步骤。", "No cooking steps were returned."))
          } else {
            partialContent
          }
        case nil:
          generateButton
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .transaction { transaction in
      if state == .streaming {
        transaction.disablesAnimations = true
      }
    }
  }

  private var streamingText: String {
    model.recipeDetailStreamingText[recipe.id] ?? ""
  }

  @ViewBuilder
  private var partialContent: some View {
    if !streamingText.isEmpty {
      MarkdownView(text: streamingText)
        .textSelection(.enabled)
    }
  }

  private var generateButton: some View {
    Button {
      model.loadDetail(for: recipe)
    } label: {
      Label(model.text("生成烹饪步骤", "Generate Cooking Steps"), systemImage: "sparkles")
    }
    .buttonStyle(.borderedProminent)
    .accessibilityIdentifier("generate-steps-\(recipe.id)")
  }

  private func retryRow(_ message: String) -> some View {
    HStack {
      Text(message)
        .font(.caption)
        .foregroundStyle(.secondary)
      Spacer()
      Button(model.text("重试", "Retry")) {
        model.loadDetail(for: recipe, force: true)
      }
      .buttonStyle(.bordered)
      .controlSize(.small)
    }
  }
}

private struct RecipeDetailLoadingView: View {
  let model: AppModel
  let recipeID: String

  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 18) {
        RecipeDetailProgressBadge()
        RecipeDetailLoadingCopy(model: model)
        Spacer(minLength: 8)
        stopButton
      }

      VStack(alignment: .leading, spacing: 14) {
        HStack(spacing: 14) {
          RecipeDetailProgressBadge()
          RecipeDetailLoadingCopy(model: model)
        }
        stopButton
          .frame(maxWidth: .infinity, alignment: .trailing)
      }
    }
    .padding(18)
    .frame(maxWidth: .infinity, minHeight: 148, alignment: .leading)
    .background(MurphyTheme.softSurface.opacity(0.72), in: .rect(cornerRadius: 16))
    .overlay {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .stroke(MurphyTheme.primary.opacity(0.14), lineWidth: 1)
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("recipe-detail-loading-\(recipeID)")
  }

  private var stopButton: some View {
    Button(model.text("停止", "Stop")) {
      model.cancelDetailGeneration(recipeID: recipeID)
    }
    .buttonStyle(.bordered)
    .controlSize(.regular)
    .accessibilityIdentifier("stop-detail-\(recipeID)")
  }
}

private struct RecipeDetailProgressBadge: View {
  var body: some View {
    ZStack {
      Circle()
        .fill(MurphyTheme.primary.opacity(0.1))
        .frame(width: 62, height: 62)
      ProgressView()
        .controlSize(.large)
        .tint(MurphyTheme.primary)
    }
  }
}

private struct RecipeDetailLoadingCopy: View {
  let model: AppModel

  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(model.text("正在生成完整烹饪步骤", "Creating the full cooking guide"))
        .font(.headline)
        .foregroundStyle(.primary)
      Text(
        model.text(
          "正在整理食材、亲子分工和安全提示，请稍等…",
          "Organizing ingredients, family roles, and safety tips…"
        )
      )
      .font(.callout)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)

      HStack(spacing: 12) {
        Label(model.text("至少 5 步", "At least 5 steps"), systemImage: "list.number")
        Label(model.text("含安全提示", "Safety included"), systemImage: "shield.checkered")
      }
      .font(.caption.weight(.medium))
      .foregroundStyle(MurphyTheme.herb)
    }
  }
}

private struct RecipeSummaryContent: View {
  let model: AppModel
  let recipe: RecipeSummary
  let isExpanded: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .center, spacing: 18) {
          RecipeIdentity(model: model, recipe: recipe)
            .frame(maxWidth: 235, alignment: .leading)

          Rectangle()
            .fill(MurphyTheme.pageEdge.opacity(0.8))
            .frame(width: 1, height: 72)
            .accessibilityHidden(true)

          if let nutrition = recipe.nutritionSummary, !nutrition.isEmpty {
            Text(nutrition)
              .font(.callout)
              .foregroundStyle(.secondary)
              .lineLimit(3)
              .fixedSize(horizontal: false, vertical: true)
              .frame(maxWidth: .infinity, alignment: .leading)
          } else {
            Spacer(minLength: 0)
          }

          RecipeDisclosureLabel(model: model, isExpanded: isExpanded)
            .frame(minWidth: 205)
        }

        VStack(alignment: .leading, spacing: 12) {
          RecipeIdentity(model: model, recipe: recipe)
          if let nutrition = recipe.nutritionSummary, !nutrition.isEmpty {
            Text(nutrition)
              .font(.callout)
              .foregroundStyle(.secondary)
          }
          RecipeDisclosureLabel(model: model, isExpanded: isExpanded)
        }
      }

      RecipeMetadataRow(recipe: recipe, model: model)
    }
  }
}

private struct RecipeIdentity: View {
  let model: AppModel
  let recipe: RecipeSummary

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(recipe.name)
        .font(.system(.title2, design: .serif, weight: .bold))
        .foregroundStyle(.primary)
      if model.pronunciationEnabled, let pinyin = RecipePronunciation.pinyin(for: recipe) {
        Text(pinyin)
          .font(.subheadline.weight(.medium))
          .foregroundStyle(MurphyTheme.jam)
          .accessibilityIdentifier("recipe-pinyin-\(recipe.id)")
      }
      if let englishName = recipe.englishName, !englishName.isEmpty {
        Text(englishName)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
    }
  }
}

private struct RecipeDisclosureLabel: View {
  let model: AppModel
  let isExpanded: Bool

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "list.number")
      Text(
        isExpanded
          ? model.text("收起详细做法", "Hide Detailed Steps")
          : model.text("查看详细做法", "View Detailed Steps")
      )
      Spacer(minLength: 2)
      Image(systemName: "chevron.right")
        .font(.caption.bold())
        .rotationEffect(.degrees(isExpanded ? 90 : 0))
    }
    .font(.subheadline.weight(.semibold))
    .foregroundStyle(.white)
    .padding(.horizontal, 16)
    .frame(minHeight: 46)
    .background(MurphyTheme.primary, in: Capsule())
    .shadow(color: MurphyTheme.primary.opacity(0.16), radius: 7, y: 3)
  }
}

private struct RecipeActionRow: View {
  let model: AppModel
  let recipe: RecipeSummary
  let speech: SpeechPlaybackService

  var body: some View {
    HStack(spacing: 8) {
      Button(action: openNameLearning) {
        Label(model.text("识字", "Learn Name"), systemImage: "character.book.closed")
      }
      .buttonStyle(MurphyPillButtonStyle(tint: MurphyTheme.primary))

      Button(action: readRecipe) {
        Label(model.text("朗读", "Read"), systemImage: "speaker.wave.2")
      }
      .buttonStyle(MurphyPillButtonStyle(tint: MurphyTheme.jam))

      if model.hasConfiguredVideo(for: recipe) {
        Button(action: openVideo) {
          Label(model.text("视频", "Video"), systemImage: "play.rectangle")
        }
        .buttonStyle(MurphyPillButtonStyle(tint: MurphyTheme.honey))
        .accessibilityIdentifier("recipe-video-\(recipe.id)")
      }
    }
  }

  private func openNameLearning() {
    model.presentedSheet = .nameLearning(recipeID: recipe.id)
  }

  private func readRecipe() {
    speech.speak(recipe.name, locale: model.isEnglish ? "en-US" : "zh-CN")
  }

  private func openVideo() {
    Task { await model.loadVideo(for: recipe) }
  }
}

private struct RecipeMetadataRow: View {
  let recipe: RecipeSummary
  let model: AppModel
  private let columns = [GridItem(.adaptive(minimum: 132), spacing: 8)]

  var body: some View {
    LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
      RecipeMetadataTile(
        label: model.text("烹饪时间", "Cook time"),
        value: recipe.estimatedTimeMinutes.map { "\($0) \(model.text("分钟", "min"))" }
          ?? model.text("待确认", "To confirm"),
        symbol: "clock",
        tint: MurphyTheme.jam,
        accessibilityIdentifier: "recipe-metadata-time-\(recipe.id)"
      )
      RecipeMetadataTile(
        label: model.text("难易程度", "Difficulty"),
        value: recipe.difficulty.map {
          RecipeMetadataFormatter.difficulty($0, isEnglish: model.isEnglish)
        } ?? model.text("待确认", "To confirm"),
        symbol: "chart.bar.fill",
        tint: MurphyTheme.herb,
        accessibilityIdentifier: "recipe-metadata-difficulty-\(recipe.id)"
      )
      RecipeMetadataTile(
        label: model.text("年龄段", "Age range"),
        value: recipe.ageRange ?? model.text("待确认", "To confirm"),
        symbol: "person.2.fill",
        tint: MurphyTheme.honey,
        accessibilityIdentifier: "recipe-metadata-age-\(recipe.id)"
      )
    }
  }
}

enum RecipeMetadataFormatter {
  static func difficulty(_ value: String, isEnglish: Bool) -> String {
    switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
    case "easy", "简单": isEnglish ? "Easy" : "简单"
    case "medium", "中等": isEnglish ? "Medium" : "中等"
    case "hard", "困难", "挑战": isEnglish ? "Challenging" : "挑战"
    default: value
    }
  }
}

private struct RecipeIngredientList: View {
  let model: AppModel
  let ingredients: [RecipeIngredient]
  private let columns = [GridItem(.adaptive(minimum: 112), spacing: 8)]

  var body: some View {
    LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
      ForEach(ingredients) { ingredient in
        Button {
          model.presentedSheet = .ingredientKnowledge(
            ingredient: Ingredient(name: ingredient.name, quantity: ingredient.quantity)
          )
        } label: {
          IngredientItemLabel(name: ingredient.name, quantity: ingredient.quantity)
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(MurphyTheme.softSurface, in: Capsule())
            .overlay {
              Capsule().stroke(MurphyTheme.pageEdge.opacity(0.56), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityLabel(
          model.text("查看\(ingredient.name)百科", "Learn about \(ingredient.name)")
        )
        .accessibilityHint(
          model.text("了解产地、产期和营养价值", "Learn about origin, season, and nutrition")
        )
        .accessibilityIdentifier("recipe-ingredient-\(ingredient.name)")
      }
    }
  }
}

private struct IngredientItemLabel: View {
  let name: String
  var quantity: String?

  init(name: String, quantity: String? = nil) {
    self.name = name
    self.quantity = quantity
  }

  var body: some View {
    HStack(spacing: 5) {
      if let emoji = IngredientEmoji.displaySymbol(forName: name) {
        Text(emoji)
          .font(.body)
          .accessibilityHidden(true)
      }
      Text(name)
        .font(.subheadline.weight(.semibold))
        .lineLimit(1)
      if let quantity, !quantity.isEmpty {
        Text(quantity)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
    }
  }
}

private struct RecipeMetadataTile: View {
  let label: String
  let value: String
  let symbol: String
  let tint: Color
  let accessibilityIdentifier: String

  var body: some View {
    HStack(spacing: 9) {
      Image(systemName: symbol)
        .font(.subheadline.weight(.semibold))
        .frame(width: 20)
        .foregroundStyle(tint)

      VStack(alignment: .leading, spacing: 2) {
        Text(label)
          .font(.caption2)
          .foregroundStyle(.secondary)
          .lineLimit(1)
        Text(value)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)
          .lineLimit(1)
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 11)
    .frame(maxWidth: .infinity, minHeight: 58, maxHeight: 58, alignment: .leading)
    .background(tint.opacity(0.09), in: .rect(cornerRadius: 13, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 13, style: .continuous)
        .stroke(tint.opacity(0.16), lineWidth: 1)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(label)，\(value)")
    .accessibilityIdentifier(accessibilityIdentifier)
  }
}

private struct RecipeStepsView: View {
  let model: AppModel
  let detail: RecipeDetail

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(
        detail.ingredients.map { "\($0.name) \($0.quantity)" }
          .joined(separator: model.isEnglish ? ", " : "、")
      )
      .font(.caption)
      .foregroundStyle(.secondary)

      ForEach(Array(detail.steps.enumerated()), id: \.element.id) { index, step in
        HStack(alignment: .top, spacing: 11) {
          Text("\(index + 1)")
            .font(.caption.bold())
            .frame(width: 28, height: 28)
            .foregroundStyle(.white)
            .background(MurphyTheme.primary, in: Circle())
          VStack(alignment: .leading, spacing: 5) {
            Text(step.title)
              .font(.subheadline.bold())
            Text(step.description)
              .font(.callout)
            if let childAction = step.childAction, !childAction.isEmpty {
              Label(childAction, systemImage: "figure.child")
                .font(.caption)
                .foregroundStyle(MurphyTheme.herb)
            }
            if step.requiresParentAssist {
              Label(
                step.parentAction ?? model.text("请家长协助", "Ask a parent for help"),
                systemImage: "shield.fill"
              )
              .font(.caption)
              .foregroundStyle(MurphyTheme.honey)
            }
            if !step.tip.isEmpty {
              Label(step.tip, systemImage: "lightbulb")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
          }
        }
        .padding(12)
        .background(MurphyTheme.softSurface.opacity(0.72), in: RoundedRectangle(cornerRadius: 14))
      }
    }
  }
}
