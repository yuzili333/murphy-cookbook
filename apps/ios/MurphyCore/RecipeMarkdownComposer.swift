import Foundation

public enum RecipeMarkdownComposer {
  public static func recommendation(
    _ response: RecommendationResponse,
    locale: AppLocale
  ) -> String {
    guard !response.recipes.isEmpty else {
      return locale == .en ? "I couldn't find a matching recipe yet." : "暂时没有找到合适的菜谱。"
    }

    let introduction = locale == .en
      ? "I found these kid-friendly recipes:"
      : "为你找到了适合小朋友参与的菜谱："
    let recipes = response.recipes.map { summary($0, locale: locale) }
    return ([introduction] + recipes).joined(separator: "\n\n")
  }

  public static func summary(_ recipe: RecipeSummary, locale: AppLocale) -> String {
    var lines = ["## \(recipe.name)"]
    if locale == .en, let englishName = recipe.englishName, !englishName.isEmpty {
      lines[0] = "## \(englishName)"
      lines.append("**\(recipe.name)**")
    }
    if let nutrition = recipe.nutritionSummary, !nutrition.isEmpty {
      lines.append(nutrition)
    }
    if let reasons = recipe.fitReasons, !reasons.isEmpty {
      lines.append(reasons.map { "- \($0)" }.joined(separator: "\n"))
    }
    if let extras = recipe.extraIngredients, !extras.isEmpty {
      let title = locale == .en ? "Extra ingredients" : "还需要"
      lines.append("**\(title)：** \(extras.joined(separator: locale == .en ? ", " : "、"))")
    }
    if let alerts = recipe.riskAlerts, !alerts.isEmpty {
      let title = locale == .en ? "Safety" : "安全提醒"
      lines.append("**\(title)：** \(alerts.joined(separator: locale == .en ? "; " : "；"))")
    }
    return lines.joined(separator: "\n\n")
  }

  public static func detail(_ detail: RecipeDetail, locale: AppLocale) -> String {
    let ingredientsTitle = locale == .en ? "Ingredients" : "准备食材"
    let stepsTitle = locale == .en ? "Steps" : "烹饪步骤"
    var lines = ["## \(detail.name)", "### \(ingredientsTitle)"]
    lines.append(contentsOf: detail.ingredients.map { "- \($0.name) \($0.quantity)" })
    lines.append("### \(stepsTitle)")
    for (index, step) in detail.steps.enumerated() {
      lines.append("\(index + 1). **\(step.title)** — \(step.description)")
      if let childAction = step.childAction, !childAction.isEmpty {
        lines.append("   - \(locale == .en ? "Child" : "小朋友")：\(childAction)")
      }
      if step.requiresParentAssist {
        let parentAction = step.parentAction
          ?? (locale == .en ? "Ask a parent for help." : "请家长协助。")
        lines.append("   - \(locale == .en ? "Parent" : "家长")：\(parentAction)")
      }
      if !step.tip.isEmpty {
        lines.append("   - \(locale == .en ? "Tip" : "小提示")：\(step.tip)")
      }
    }
    return lines.joined(separator: "\n")
  }
}
