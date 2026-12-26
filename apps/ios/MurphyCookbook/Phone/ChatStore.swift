import MurphyCore
import SwiftUI

enum ChatFailure: String, Codable, Error {
  case offline, connection, timeout, generation, limited, interrupted

  static func classify(_ error: Error) -> Self {
    if let known = error as? Self { return known }
    if let api = error as? APIError {
      switch api.status {
      case 429: return .limited
      case 408, 504: return .timeout
      case 502, 503: return .connection
      default: return .generation
      }
    }
    if let network = error as? URLError {
      switch network.code {
      case .notConnectedToInternet, .dataNotAllowed: return .offline
      case .timedOut: return .timeout
      case .networkConnectionLost, .cancelled: return .interrupted
      case .cannotParseResponse, .cannotDecodeContentData: return .generation
      default: return .connection
      }
    }
    return .generation
  }

  @MainActor func message(_ model: AppModel) -> String {
    switch self {
    case .offline: model.text("网络不可用，可离线继续。", "You’re offline. You can continue locally.")
    case .connection: model.text("暂时连不上 Murphy 服务，请稍后重试。", "Can’t reach Murphy. Try again shortly.")
    case .timeout: model.text("等待回复超时，请重试。", "The reply timed out. Please try again.")
    case .generation:
      model.text("未能生成有效回复，请重试。", "Murphy couldn’t generate a valid reply. Try again.")
    case .limited: model.text("请求过多，请稍后再试。", "Too many requests. Try again later.")
    case .interrupted: model.text("回复未完成，可以重试。", "The reply was interrupted. Try again.")
    }
  }
}

struct KitchenAction: Codable {
  var action: String
  var index: Int?
  var value: String?
  var recipe: RecipeSummary?
  var servings: Int?
}
struct Talk: Codable, Identifiable {
  var id = UUID()
  var user = false
  var text = ""
  var cards: [RecipeSummary] = []
  var photos: [String] = []
  var audio: String?
  var ingredients: [Ingredient] = []
  var proposal: KitchenAction?
  var rating: Bool?
  var failed = false
  var failure: ChatFailure?
  var servings: Int?
  var directions: Bool?
  var progress: ReplyProgress?
  var local = false
  var media: [String] { photos + [audio].compactMap { $0 } }
}
struct Discussion: Codable, Identifiable {
  var id = UUID()
  var title = ""
  var pinned = false
  var draft = ""
  var context: RecipeSummary?
  var contextServings: Int?
  var lines: [Talk] = []
  var selectedServings: Int? {
    if let last = lines.last(where: { !$0.cards.isEmpty }) { return last.servings }
    return contextServings
  }
  var recipes: [RecipeSummary] {
    lines.last(where: { !$0.cards.isEmpty })?.cards ?? [context].compactMap { $0 }
  }
}

@MainActor @Observable final class ChatStore {
  private let folder: URL
  private var generation: Task<Void, Never>?
  private var token: UUID?
  private var archive: URL { folder.appending(path: "conversations.json") }
  var history: [Discussion]
  var current: Discussion
  var memory: [String] { didSet { defaults.set(memory, forKey: "chat.memory") } }
  private let defaults: UserDefaults
  var busy: Bool { token != nil }
  private(set) var progress: ReplyProgress?
  func active(_ id: UUID) -> Bool { token == id }
  var cookOnOpen: String?
  var storageError = false
  init(defaults: UserDefaults) {
    self.defaults = defaults
    memory = defaults.stringArray(forKey: "chat.memory") ?? []
    let id = defaults.string(forKey: "chat.folder") ?? UUID().uuidString
    if defaults.string(forKey: "chat.folder") == nil { defaults.set(id, forKey: "chat.folder") }
    let dir = URL.applicationSupportDirectory.appending(
      path: "KitchenChat/" + id, directoryHint: .isDirectory)
    folder = dir
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var directory = dir
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? directory.setResourceValues(values)
    let saved =
      (try? JSONDecoder().decode(
        [Discussion].self, from: Data(contentsOf: dir.appending(path: "conversations.json")))) ?? []
    current = saved.first ?? Discussion()
    history = Array(saved.dropFirst())
    if let last = current.lines.last, !last.user && last.text.isEmpty && last.cards.isEmpty {
      current.lines[current.lines.count - 1].failed = true
    }
  }
  func persist() {
    do {
      try JSONEncoder().encode([current] + history).write(
        to: archive, options: [.atomic, .completeFileProtection])
      storageError = false
    } catch { storageError = true }
  }
  private func save(_ data: Data, ext: String) -> String? {
    let file = UUID().uuidString + "." + ext
    do {
      try data.write(to: folder.appending(path: file), options: [.atomic, .completeFileProtection])
      return file
    } catch { return nil }
  }
  func file(_ key: String) -> URL { folder.appending(path: key) }
  func select(_ next: Discussion = Discussion()) {
    stop()
    history.removeAll { $0.id == next.id }
    if !current.lines.isEmpty || !current.draft.isEmpty || current.context != nil {
      history.insert(current, at: 0)
    }
    current = next
    persist()
  }
  func update(_ item: Discussion) {
    if item.id == current.id {
      current = item
    } else if let i = history.firstIndex(where: { $0.id == item.id }) {
      history[i] = item
    }
    persist()
  }
  func remove(thread: UUID? = nil, line: UUID? = nil) {
    let removed: [Talk]
    if let line {
      stop()
      removed = current.lines.filter { $0.id == line }
      current.lines.removeAll { $0.id == line }
    } else if thread == current.id {
      stop()
      removed = current.lines
      current = Discussion()
    } else {
      removed = history.first { $0.id == thread }?.lines ?? []
      history.removeAll { $0.id == thread }
    }
    persist()
    let keep = Set(([current] + history).flatMap { $0.lines.flatMap(\.media) })
    for key in removed.flatMap(\.media) where !keep.contains(key) {
      try? FileManager.default.removeItem(at: file(key))
    }
  }
  func ask(recipe: RecipeSummary, kitchen: PhoneKitchen, servings: Int? = nil) {
    select(Discussion(title: recipe.displayTitle, context: recipe, contextServings: servings))
    kitchen.opened = nil
    kitchen.tab = .search
  }
  func stop() {
    generation?.cancel()
    generation = nil
    if let token, current.lines.last?.id == token {
      if current.lines.last?.text.isEmpty == true {
        current.lines.removeLast()
      } else {
        current.lines[current.lines.count - 1].failed = true
      }
    }
    token = nil
    progress = nil
    persist()
  }
  func continueOffline(_ id: UUID, kitchen: PhoneKitchen) {
    guard token == id, let last = current.lines.last, current.lines.count >= 2 else { return }
    let query = current.lines[current.lines.count - 2]
    guard query.user else { return }
    let prefix = Array(current.lines.dropLast(2))
    stop()
    if last.text.isEmpty && last.cards.isEmpty {
      current.lines = prefix
    } else {
      // Keep the partial answer in history when starting the local branch.
      select(
        Discussion(
          title: current.title, context: current.context,
          contextServings: current.contextServings, lines: prefix))
    }
    submit(query, kitchen, offline: true)
  }
  func branch(_ line: Talk, retry: Bool, kitchen: PhoneKitchen, offline: Bool = false) {
    guard !busy, let i = current.lines.firstIndex(where: { $0.id == line.id }),
      let j = current.lines[...i].lastIndex(where: { $0.user })
    else { return }
    let query = current.lines[j]
    if !retry || i != current.lines.count - 1 {
      select(
        Discussion(
          title: current.title, draft: retry ? "" : query.text, context: current.context,
          contextServings: current.contextServings, lines: Array(current.lines.prefix(j))))
    } else {
      current.lines.removeSubrange(j...)
    }
    if retry { submit(query, kitchen, offline: offline) }
  }
  func showDirections(_ recipe: RecipeSummary, servings: Int?, kitchen: PhoneKitchen) {
    guard !busy, kitchen.prefs.allows(recipe) else { return }
    let title = kitchen.model.text(
      "\(recipe.displayTitle)怎么做？", "How do I make \(recipe.displayTitle)?")
    if current.title.isEmpty { current.title = title }
    current.lines.append(Talk(user: true, text: title))
    appendDirections(recipe, servings: servings, kitchen: kitchen)
  }

  private func appendDirections(_ recipe: RecipeSummary, servings: Int?, kitchen: PhoneKitchen) {
    current.lines.append(
      Talk(
        text: kitchen.model.text("跟我一步步做吧。", "Let’s make it step by step."),
        cards: [recipe], servings: servings, directions: true))
    persist()
    if recipe.bundledDish == nil && kitchen.model.recipeDetails[recipe.id] == nil {
      kitchen.detail(recipe)
    }
  }

  // Only intercept unambiguous requests. Ingredient questions still go to Chat.
  private func requestedDish(_ query: Talk, kitchen: PhoneKitchen) -> RecipeSummary? {
    guard query.media.isEmpty, query.ingredients.isEmpty else { return nil }
    let text = query.text.lowercased().trimmingCharacters(
      in: .whitespacesAndNewlines.union(.punctuationCharacters))
    if [
      "做法", "怎么做", "这道菜怎么做", "步骤", "查看做法", "directions", "show directions", "show me the steps",
      "how do i make it", "how do i make this",
    ].contains(text) {
      return current.recipes.count == 1 ? current.recipes.first : nil
    }
    let candidates = current.recipes + kitchen.recipes
    return candidates.first { dish in
      [dish.displayTitle.lowercased(), dish.name.lowercased()].contains { title in
        [
          title + "怎么做", title + "的做法", title + "做法", "how do i make " + title,
          "how to make " + title, "how do i cook " + title,
        ].contains(text)
      }
    }
  }

  func send(
    _ text: String, _ images: [Data], _ audio: Data?, _ ingredients: [Ingredient],
    kitchen: PhoneKitchen
  ) {
    guard !busy else { return }
    let photos = images.compactMap { save($0, ext: "jpg") }
    let voice = audio.flatMap { save($0, ext: "wav") }
    current.draft = ""
    submit(
      Talk(
        user: true, text: String(text.prefix(2000)), photos: photos, audio: voice,
        ingredients: ingredients), kitchen)
  }
  private func submit(_ query: Talk, _ kitchen: PhoneKitchen, offline: Bool = false) {
    let model = kitchen.model
    let context = current.recipes
    let servings = current.selectedServings
    let snapshots = context.map {
      $0.chatSnapshot(servings: servings, detail: model.recipeDetails[$0.id])
    }
    let turns = current.lines.suffix(16).map { line in
      let details = (line.cards.map(\.name) + line.ingredients.map(\.name)).joined(separator: ", ")
      return [
        "role": line.user ? "user" : "assistant",
        "text": String((line.text + " " + details).prefix(2000)),
      ]
    }
    if current.title.isEmpty { current.title = String(query.text.prefix(38)) }
    current.lines.append(query)
    if context.contains(where: { !kitchen.prefs.allows($0) }) {
      current.lines.append(
        Talk(
          text: model.text(
            "这道菜与当前忌口设置不符，请换一道菜。", "Choose another dish that matches your food settings.")))
      persist()
      return
    }
    let requested = requestedDish(query, kitchen: kitchen)
    if let dish = requested, kitchen.prefs.allows(dish),
      !kitchen.online || offline || context.contains(dish)
    {

      appendDirections(dish, servings: context.contains(dish) ? servings : nil, kitchen: kitchen)
      return
    }
    if !kitchen.online || offline {
      if context.count == 1, let recipe = context.first,
        let response = Self.localAction(
          query.text, recipe: recipe, servings: servings, model: model)
      {
        current.lines.append(response)
        persist()
        return
      }
      let search = ([query.text] + query.ingredients.map(\.phoneName)).joined(separator: " ")
      let matches = local(search, kitchen)
      current.lines.append(
        Talk(
          text: matches.isEmpty
            ? model.text("本地没找到匹配的菜，换一种食材试试。", "No local match. Try another ingredient.")
            : model.text("离线时也能做这些菜。", "Here’s what we can make offline."), cards: matches,
          local: true))
      persist()
      return
    }
    let answer = Talk()
    token = answer.id
    progress = ReplyProgress()
    progress?.record("connecting", model.text("正在连接…", "Connecting…"))
    current.lines.append(answer)
    persist()
    generation = Task {
      guard !Task.isCancelled, token == answer.id else { return }
      let index = current.lines.count - 1
      defer {
        if token == answer.id {
          token = nil
          progress = nil
          generation = nil
          persist()
        }
      }
      do {
        let stream = try await model.api.chat(
          message: query.text, history: turns, recipes: snapshots, ingredients: query.ingredients,
          favorites: Array(model.favorites.prefix(30).map { $0.recipe.displayTitle }),
          memory: memory, allergens: model.exclusions, locale: model.locale)
        for try await event in stream {
          guard !Task.isCancelled, token == answer.id else { return }
          if event.type == "error" {
            throw event.code == "MODEL_TIMEOUT" ? ChatFailure.timeout : ChatFailure.generation
          }
          if let delta = event.delta { current.lines[index].text += delta }
          if event.type == "status" { progress?.record(event) }
          if let data = event.props?.data {
            if event.cardType == "recipe-card" {
              struct Meals: Decodable { let recipes: [RecipeSummary] }
              let cards = try data.decode(Meals.self).recipes.map { card in
                try Self.resolve(card, preferences: kitchen.prefs)
              }
              current.lines[index].cards = cards
              current.lines[index].directions = cards.count == 1 && cards.first?.id == requested?.id
            } else if event.cardType == "serving-change" {
              struct Change: Decodable { let servings: Int }
              let count = try data.decode(Change.self).servings
              guard (1...12).contains(count), context.count == 1, let recipe = context.first,
                kitchen.prefs.allows(recipe)
              else { throw ChatFailure.generation }
              current.lines[index].cards = [recipe]
              current.lines[index].servings = count
            } else if event.cardType == "kitchen-action" {
              var proposal = try data.decode(KitchenAction.self)
              if let n = proposal.index, current.recipes.indices.contains(n - 1) {
                proposal.recipe = current.recipes[n - 1]
                proposal.servings = current.selectedServings
              }
              current.lines[index].proposal = proposal
            }
          }
        }
        guard token == answer.id else { return }
        if current.lines[index].text.isEmpty && current.lines[index].cards.isEmpty
          && current.lines[index].proposal == nil
        {
          throw ChatFailure.generation
        }
        progress?.complete()
        current.lines[index].progress = progress
      } catch {
        if token == answer.id {
          current.lines[index].failed = true
          current.lines[index].failure = .classify(error)
        }
      }
    }
  }
  // Chat returns references. Keep the original local identity, amounts and dietary tags.
  static func resolve(_ card: RecipeSummary, preferences: KitchenPreferences) throws
    -> RecipeSummary
  {
    let recipe: RecipeSummary
    if card.id.hasPrefix("murphy.") {
      guard let local = card.bundledDish else { throw ChatFailure.generation }
      recipe = local.summary
    } else {
      recipe = card
    }
    guard preferences.allows(recipe) else { throw ChatFailure.generation }
    return recipe
  }

  static func localAction(
    _ text: String, recipe: RecipeSummary, servings: Int?, model: AppModel
  ) -> Talk? {
    let query = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    switch query {
    case "加入购物清单", "add to my shopping list":
      return Talk(
        text: model.text("要把这道菜的食材加入购物清单吗？", "Add these ingredients to your shopping list?"),
        proposal: KitchenAction(action: "shopping", recipe: recipe, servings: servings), local: true
      )
    case "有什么食材可以替换？", "what can i substitute?":
      guard let pair = localSwap(recipe) else {
        return Talk(
          text: model.text(
            "本机没有这道菜的替换建议，请联网再问我。",
            "I don’t have a local swap for this dish. Ask me again online."), local: true)
      }
      let advice = model.text(
        "\(pair.item.phoneText)可以换成\(pair.zh)。",
        "Try \(pair.en) instead of \(pair.item.lowercased()).")
      return Talk(
        text: advice
          + model.text(
            " 请和大人一起核对过敏原和做法。", " Check allergens and directions with a grown-up."), local: true)
    default:
      guard let count = servingCount(query) else { return nil }
      return Talk(
        text: model.text(
          "已按 \(count) 人份换算可识别的用量。",
          "Scaled numeric amounts for \(count)."), cards: [recipe], servings: count, local: true)
    }
  }

  // Choose a substitution for an ingredient actually present. Do not change the recipe or list.
  static func localSwap(_ recipe: RecipeSummary) -> (item: String, en: String, zh: String)? {
    let swaps = [
      ("Broccoli", "cauliflower", "菜花"),
      ("Cherry tomatoes", "regular tomatoes", "普通番茄"),
      ("Lime juice", "lemon juice", "柠檬汁"),
      ("Lemon juice", "lime juice", "青柠汁"),
      ("Cooked potatoes", "cooked sweet potatoes", "熟红薯"),
      ("Red onion", "chives", "香葱"),
      ("Dill", "basil", "罗勒"),
      ("Strawberries", "diced mango", "芒果丁"),
      ("Banana", "mashed ripe pear", "熟梨泥"),
      ("Avocado", "diced tomatoes", "番茄丁"),
      ("Carrot", "bell pepper strips", "甜椒条"),
      ("Green peas", "cooked corn", "熟玉米粒"),
      ("Basil leaves", "parsley", "欧芹"),
      ("Baby spinach", "finely chopped spinach", "切碎的菠菜"),
      ("Cooked corn", "cooked green peas", "熟青豆"),
      ("Red apple", "pear slices", "梨片"),
      ("Maple syrup", "date syrup", "椰枣糖浆"),
      ("Raisins", "chopped dried cranberries", "切碎的蔓越莓干"),
      ("Dark chocolate chips", "diced strawberries", "草莓丁"),
      ("Apples", "firm pears", "脆梨"),
      ("Mango", "strawberries", "草莓"),
      ("Mint leaves", "basil leaves", "罗勒叶"),
    ]
    let names = Set((recipe.ingredients ?? []).map { $0.name.lowercased() })
    return swaps.first { names.contains($0.0.lowercased()) }
  }

  private static func servingCount(_ query: String) -> Int? {
    if query == "改成四人份" || query == "make it for four" { return 4 }
    let match =
      query.wholeMatch(of: #/改成\s*(\d{1,2})\s*人份/#)
      ?? query.wholeMatch(of: #/make it for (\d{1,2})(?: people)?/#)
    guard let match, let count = Int(match.1), (1...12).contains(count) else { return nil }
    return count
  }

  private func local(_ text: String, _ kitchen: PhoneKitchen) -> [RecipeSummary] {
    let words = text.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 2 }
    let tokens = words.filter {
      ![
        "what", "with", "can", "make", "have", "for", "and", "the", "some", "quick", "dinner",
        "ideas", "minutes", "minute", "today", "cook", "tonight", "surprise",
      ].contains($0)
    }
    let quick =
      text.localizedCaseInsensitiveContains("quick") || text.contains("20") || text.contains("15")
    let limit = text.contains("15") ? 15 : 20
    let recipes = kitchen.recipes.filter { !quick || ($0.estimatedTimeMinutes ?? 999) <= limit }
    let exact = recipes.filter { $0.matches(text) }
    if !exact.isEmpty { return Array(exact.prefix(3)) }
    let hits = recipes.map { dish in (dish, tokens.filter { dish.matches($0) }.count) }.filter {
      $0.1 > 0
    }.sorted { $0.1 > $1.1 }
    if !hits.isEmpty { return hits.prefix(3).map { $0.0 } }
    let foods = PantryItem.all.filter {
      text.contains($0.name.phoneText) || text.lowercased().contains($0.id)
    }
    return Array(
      recipes.filter {
        !$0.pantryIDs.isDisjoint(with: foods.map(\.id))
          || (foods.isEmpty
            && (tokens.isEmpty || quick || text.contains("推荐") || text.contains("惊喜")))
      }.prefix(3))
  }
}
