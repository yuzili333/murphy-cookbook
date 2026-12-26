import MurphyCore
import SwiftUI

extension RecipeSummary {
  // Matching the photo by title never confers the bundled recipe's safety checks or steps.
  var finishedPhoto: String? {
    if let dish = bundledDish { return dish.photo }
    for title in [name, englishName].compactMap({ $0 }) {
      let key = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
      if let photo = Self.dishPhotos[key] { return photo }
    }
    return nil
  }

  private static let dishPhotos: [String: String] = {
    let chinese = Bundle.main.path(forResource: "zh-Hans", ofType: "lproj").flatMap(
      Bundle.init(path:))
    var photos = [String: String]()
    for dish in PhoneDish.all {
      let name = dish.summary.name
      photos[name.lowercased()] = dish.photo
      if let translation = chinese?.localizedString(forKey: name, value: nil, table: nil) {
        photos[translation.lowercased()] = dish.photo
      }
    }
    return photos
  }()

  var baseServings: Int { max(1, servings ?? 2) }

  // Keep the original recipe identity and quantities in storage. Scale only the outgoing snapshot.
  func chatSnapshot(servings target: Int?, detail: RecipeDetail?) -> RecipeSummary {
    var snapshot = self
    let count = target ?? baseServings
    let ratio = Double(count) / Double(baseServings)
    if let detail, !detail.ingredients.isEmpty { snapshot.ingredients = detail.ingredients }
    snapshot.servings = count
    snapshot.ingredients = snapshot.ingredients?.map { item in
      guard ratio != 1, let amount = IngredientAmount(item.quantity) else { return item }
      var scaled = item
      scaled.quantity = amount.formatted(amount.value * ratio)
      return scaled
    }
    return snapshot
  }
}

struct FoodPhoto: View {
  let recipe: RecipeSummary
  var aspect: CGFloat = 1

  var body: some View {
    Color(red: 0.98, green: 0.96, blue: 0.89).aspectRatio(aspect, contentMode: .fit)
      .overlay {
        if let photo = recipe.finishedPhoto {
          Image(photo).resizable().scaledToFill()
        } else {
          GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height) * 0.72
            Circle().fill(.white)
              .shadow(color: Color.kitchenGreen.opacity(0.10), radius: size * 0.05, y: size * 0.04)
              .overlay {
                Circle().stroke(Color.kitchenGreen.opacity(0.14), lineWidth: 1).padding(size * 0.10)
              }
              .overlay {
                Image("PhForkKnifeDuotone").resizable().scaledToFit().foregroundStyle(
                  Color.kitchenGreen
                )
                .frame(width: size * 0.42)
              }
              .frame(width: size, height: size)
              .frame(maxWidth: .infinity, maxHeight: .infinity)
          }
        }
      }.clipped().accessibilityHidden(true)
  }
}

struct SaveDish: View {
  @Environment(PhoneKitchen.self) private var kitchen
  let recipe: RecipeSummary
  @Environment(\.accessibilityReduceMotion) private var reduce
  var overlay = true
  var body: some View {
    let saved = kitchen.model.isFavorite(recipe.id)
    Button {
      Task { await kitchen.toggle(recipe) }
    } label: {
      if kitchen.saving.contains(recipe.id) {
        ProgressView().frame(width: 44, height: 44)
      } else {
        Image(saved ? "PhHeartFill" : "PhHeartDuotone")
          .resizable().scaledToFit().frame(width: overlay ? 21 : 25)
          .foregroundStyle(saved ? Color.tomato : (overlay ? .kitchenGreen : .avocado))
          .contentTransition(.opacity)
          .animation(reduce ? nil : .easeInOut(duration: 0.15), value: saved)
          .frame(width: 32, height: 32)
          .background(.white.opacity(overlay ? 0.96 : 0), in: Circle())
          .frame(width: 44, height: 44)
      }
    }.disabled(kitchen.saving.contains(recipe.id))
      .buttonStyle(.plain)
      .accessibilityLabel(
        saved ? "Remove \(recipe.displayTitle) from Cookbooks" : "Save \(recipe.displayTitle)"
      )
      .sensoryFeedback(.selection, trigger: saved)
      .accessibilityIdentifier("save-\(recipe.id)")
  }
}

struct RecipeFacts: View {
  let recipe: RecipeSummary
  var compact = false
  @Environment(\.dynamicTypeSize) private var typeSize
  var body: some View {
    let layout =
      typeSize >= .xxxLarge
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
      : AnyLayout(HStackLayout(spacing: 14))
    layout {
      if let minutes = recipe.estimatedTimeMinutes {
        Label("\(minutes) min", systemImage: "clock")
      }
      if !compact && (recipe.bundledDish != nil || recipe.servings != nil) {
        let count = recipe.baseServings
        Label(
          String.phoneChinese ? "\(count) 人份" : count == 1 ? "1 serving" : "\(count) servings",
          systemImage: "person.2")
      }
      if let difficulty = recipe.difficulty {
        Text(difficulty.capitalized.phoneText)
      }
    }.font(.subheadline).foregroundStyle(.secondary)
  }
}

struct RecipeTile: View {
  @Environment(PhoneKitchen.self) private var kitchen
  let recipe: RecipeSummary
  var source: String?
  @Environment(\.dishNamespace) private var namespace
  var body: some View {
    Button {
      kitchen.open(recipe, source: source ?? recipe.id)
    } label: {
      VStack(alignment: .leading, spacing: 7) {
        FoodPhoto(recipe: recipe, aspect: 1.35).clipShape(RoundedRectangle(cornerRadius: 16))
          .dishSource(
            source ?? recipe.id, in: namespace)
        Text(recipe.displayTitle).font(.subheadline.bold()).multilineTextAlignment(.leading)
        if let minutes = recipe.estimatedTimeMinutes {
          Label("\(minutes) min", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
        }
      }
    }.buttonStyle(.plain)
      .accessibilityIdentifier("open-" + recipe.id)
      .overlay(alignment: .topTrailing) { SaveDish(recipe: recipe) }
  }
}

struct RecipeRow: View {
  @Environment(PhoneKitchen.self) private var kitchen
  let recipe: RecipeSummary
  @Environment(\.dishNamespace) private var namespace
  var body: some View {
    HStack {
      Button {
        kitchen.open(recipe, source: "row-" + recipe.id)
      } label: {
        HStack(spacing: 12) {
          FoodPhoto(recipe: recipe).frame(width: 80).clipShape(RoundedRectangle(cornerRadius: 10))
            .dishSource("row-" + recipe.id, in: namespace)
          VStack(alignment: .leading, spacing: 6) {
            Text(recipe.displayTitle).font(.headline).multilineTextAlignment(.leading)
            RecipeFacts(recipe: recipe, compact: true)
          }.frame(maxWidth: .infinity, alignment: .leading)
        }
      }.buttonStyle(.plain).accessibilityIdentifier("open-" + recipe.id)
      SaveDish(recipe: recipe, overlay: false)
    }
  }
}

private enum BookFilter: String, CaseIterable {
  case all = "All"
  case quick = "Quick meals"
  case breakfast = "Breakfast"
  case meals = "Lunch + Dinner"
  func includes(_ recipe: RecipeSummary) -> Bool {
    switch self {
    case .all: true
    case .quick: (recipe.estimatedTimeMinutes ?? .max) <= 15
    case .breakfast:
      recipe.bundledDish?.breakfast
        ?? recipe.displayTitle.localizedCaseInsensitiveContains("breakfast")
    case .meals:
      recipe.bundledDish.map { [.lunch, .dinner].contains($0.meal) } ?? !Self.breakfast.includes(
        recipe)
    }
  }
}

private enum BookSection: String, CaseIterable {
  case saved = "Saved"
  case cooked = "Cooked"
  case history = "History"
  case shopping = "Shopping"
  case awards = "Awards"

  var icon: String {
    switch self {
    case .saved: "PhHeartDuotone"
    case .cooked: "PhCookingPotDuotone"
    case .history: "PhClockDuotone"
    case .shopping: "PhListDuotone"
    case .awards: "PhSparkleDuotone"
    }
  }
}

struct PhoneLibrary: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.dynamicTypeSize) private var typeSize
  @AppStorage("phone.bookTitle") private var title = "Murphy’s Cookbook"
  @State private var draft = ""
  @State private var editing = false
  @State private var filter = BookFilter.all
  @State private var grid = true
  @State private var alphabetical = false
  @State private var section = BookSection.saved

  private var saved: [RecipeSummary] {
    kitchen.model.favorites.map(\.recipe).filter(kitchen.prefs.allows)
  }

  var body: some View {
    VStack(spacing: 12) {
      HStack(spacing: 12) {
        Image("MurphyMascot").resizable().scaledToFit().frame(width: 48, height: 48)
          .accessibilityHidden(true)
        Text(title.phoneText).font(.title.bold()).foregroundStyle(Color.avocado)
          .minimumScaleFactor(0.75).lineLimit(2).accessibilityAddTraits(.isHeader)
        Spacer(minLength: 0)
        Menu {
          Button("Rename cookbook", systemImage: "pencil") {
            draft = title.phoneText
            editing = true
          }
          ShareLink(item: ([title.phoneText] + saved.map(\.displayTitle)).joined(separator: "\n"))
            .disabled(saved.isEmpty)
        } label: {
          Image(systemName: "ellipsis").font(.headline).frame(width: 44, height: 44)
            .background(Color.avocado.opacity(0.07), in: Circle())
        }.accessibilityLabel(kitchen.model.text("食谱集选项", "Cookbook options"))
      }.padding(.horizontal, 18).padding(.top, 8)

      ViewThatFits(in: .horizontal) {
        sections
        ScrollView(.horizontal) { sections }.scrollIndicators(.hidden)
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          switch section {
          case .saved, .cooked: recipes
          case .history: PhoneHistory()
          case .shopping: ShoppingView(list: kitchen.shopping)
          case .awards: PhoneAwards().padding(.top, 8)
          }
        }.padding(.horizontal, 18).padding(.bottom, 24)
      }.id(section)
    }
    .tint(.avocado)
    .alert("Rename cookbook", isPresented: $editing) {
      TextField("Cookbook name", text: $draft)
      Button("Cancel", role: .cancel) {}
      Button("Save") {
        title = String(draft.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
      }
      .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
  }

  private var sections: some View {
    HStack(spacing: 2) {
      ForEach(BookSection.allCases, id: \.self) { value in
        let selected = value == section
        Button {
          section = value
          filter = .all
        } label: {
          VStack(spacing: 4) {
            Image(value.icon).resizable().scaledToFit().frame(width: 24, height: 24)
              .accessibilityHidden(true)
            Text(
              value == .shopping ? kitchen.model.text("购物", "Shopping") : value.rawValue.phoneText
            )
            .font(.caption.weight(.semibold)).fixedSize()
          }
          .frame(maxWidth: .infinity, minHeight: 60).padding(.horizontal, 3)
          .foregroundStyle(selected ? Color.kitchenGreen : .avocado)
          .background(selected ? Color.lime : .clear, in: .rect(cornerRadius: 16))
          .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
      }
    }.padding(.horizontal, 12)
  }

  private var recipes: some View {
    let suggesting = section == .saved && saved.isEmpty
    let source =
      section == .cooked
      ? kitchen.prefs.cooked.filter(kitchen.prefs.allows)
      : suggesting
        ? kitchen.allowedDishes.sorted { $0.breakfast && !$1.breakfast }.map(\.summary) : saved
    let filtered = source.filter(filter.includes)
    let items = alphabetical ? filtered.sorted { $0.displayTitle < $1.displayTitle } : filtered
    let tiles = grid && !typeSize.isAccessibilitySize
    return VStack(alignment: .leading, spacing: 14) {
      if suggesting {
        Text("Tap a heart to save your first recipe.").foregroundStyle(.secondary).padding(.top, 8)
        Text(kitchen.model.text("试试这些菜谱", "Recipes to try")).font(.title2.bold())
      }
      if source.isEmpty && section == .cooked {
        ContentUnavailableView(
          "Nothing cooked here yet", systemImage: "frying.pan",
          description: Text("Finish a recipe to find it here."))
      } else {
        HStack(spacing: 8) {
          Menu {
            Picker("Collection", selection: $filter) {
              ForEach(BookFilter.allCases, id: \.self) { value in
                Text(value.rawValue.phoneText).tag(value)
              }
            }
          } label: {
            Label(filter.rawValue.phoneText, systemImage: "line.3.horizontal.decrease")
              .frame(minHeight: 44)
          }
          Spacer()
          Menu {
            Button("Recent") { alphabetical = false }
            Button("Name") { alphabetical = true }
          } label: {
            Label((alphabetical ? "Name" : "Recent").phoneText, systemImage: "arrow.up.arrow.down")
              .frame(minHeight: 44)
          }
          if !typeSize.isAccessibilitySize {
            Button {
              grid.toggle()
            } label: {
              Image(systemName: grid ? "list.bullet" : "square.grid.2x2").font(.title3)
                .frame(width: 44, height: 44)
            }.accessibilityLabel((grid ? "List view" : "Grid view").phoneText)
          }
        }.font(.subheadline.weight(.medium))
        if items.isEmpty {
          ContentUnavailableView(
            "No matching recipes", systemImage: "line.3.horizontal.decrease.circle")
        }
        LazyVGrid(
          columns: Array(
            repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: tiles ? 2 : 1),
          spacing: 22
        ) {
          ForEach(items) { recipe in
            if tiles {
              RecipeTile(recipe: recipe, source: "library-" + recipe.id)
            } else {
              RecipeRow(recipe: recipe)
            }
          }
        }
      }
    }
  }
}

struct PhoneHistory: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @State private var confirmClear = false
  var body: some View {
    let recent = kitchen.recents.filter(kitchen.prefs.allows)
    VStack(alignment: .leading, spacing: 16) {
      if let progress = kitchen.progress, kitchen.prefs.allows(progress.recipe) {
        KitchenButton(title: "Continue cooking".phoneText + " · " + progress.recipe.displayTitle) {
          kitchen.open(progress.recipe)
        }
      }
      HStack {
        Text("Recently viewed").font(.title2.bold())
        Spacer()
        if !recent.isEmpty {
          Button("Clear") { confirmClear = true }.frame(minHeight: 44)
        }
      }
      if recent.isEmpty {
        Text(kitchen.model.text("打开过的菜谱会显示在这里。", "Recipes you open will appear here."))
          .foregroundStyle(.secondary)
      }
      ForEach(recent) { RecipeRow(recipe: $0) }
    }.confirmationDialog("Clear recently viewed recipes?", isPresented: $confirmClear) {
      Button("Clear recently viewed recipes", role: .destructive) { kitchen.clearRecents() }
    }
  }
}

struct PhoneAwards: View {
  @Environment(PhoneKitchen.self) private var kitchen
  var body: some View {
    let stats = kitchen.prefs
    VStack(alignment: .leading, spacing: 24) {
      award("My first recipe", "Finish a recipe", "star.fill", stats.total, 1)
      award("Breakfast hero", "Make three breakfasts", "sun.max.fill", stats.breakfasts, 3)
      award(
        "Veggie explorer", "Cook with five different veggies", "carrot.fill",
        stats.vegetables.count, 5)
      award("Little chef", "Finish ten recipes", "frying.pan.fill", stats.total, 10)
    }
  }

  private func award(
    _ name: String, _ description: String, _ icon: String, _ count: Int, _ target: Int
  ) -> some View {
    HStack(spacing: 16) {
      Image(systemName: icon).font(.title).foregroundStyle(
        count >= target ? Color.kitchenGreen : .secondary
      )
      .frame(width: 60, height: 60).background(
        count >= target ? Color.lime : Color.avocado.opacity(0.08), in: Circle())
      VStack(alignment: .leading, spacing: 6) {
        Text(name.phoneText).font(.headline)
        Text(description.phoneText).font(.subheadline).foregroundStyle(.secondary)
        ProgressView(value: Double(min(count, target)), total: Double(target)).tint(.avocado)
      }
      if count >= target { Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.avocado) }
    }
  }
}

// Numeric amounts can be scaled and combined. Leave ranges and free text like “to taste” intact.
struct IngredientAmount {
  private static let fractions: [(String, Double)] = [
    ("⅛", 0.125), ("⅙", 1.0 / 6), ("¼", 0.25), ("⅓", 1.0 / 3), ("⅜", 0.375),
    ("½", 0.5), ("⅝", 0.625), ("⅔", 2.0 / 3), ("¾", 0.75), ("⅚", 5.0 / 6), ("⅞", 0.875),
  ]
  private static let units = [
    "cup": "杯", "tbsp": "汤匙", "tsp": "茶匙", "oz": "盎司", "slice": "片",
    "handful": "把", "g": "克", "kg": "千克", "ml": "毫升", "l": "升",
  ]
  private static let plurals = ["cup": "cups", "slice": "slices", "handful": "handfuls"]
  let value: Double
  let unit: String

  init?(_ text: String) {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard
      let match = trimmed.wholeMatch(
        of: #/(?:(\d+)(?:\s+|(?=[⅛⅙¼⅓⅜½⅝⅔¾⅚⅞])))?(\d+\/\d+|[⅛⅙¼⅓⅜½⅝⅔¾⅚⅞]|\d+(?:\.\d+)?)\s*(\p{L}*)/#
      )
    else { return nil }
    let number = String(match.2)
    let parts = number.split(separator: "/")
    let fraction = Self.fractions.first { $0.0 == number }?.1
    let amount: Double
    if parts.count == 2, let top = Double(parts[0]), let bottom = Double(parts[1]), bottom > 0 {
      amount = top / bottom
    } else if let fraction {
      amount = fraction
    } else {
      guard match.1 == nil, let plain = Double(number) else { return nil }
      amount = plain
    }
    let whole = match.1.flatMap { Double($0) } ?? 0
    value = whole + amount
    guard value.isFinite else { return nil }
    let suffix = String(match.3).lowercased()
    unit =
      Self.plurals.first { $0.value == suffix }?.key
      ?? Self.units.first { $0.value == suffix }?.key ?? suffix
  }

  func formatted(_ count: Double, localized: Bool = false) -> String {
    let whole = count.rounded(.down)
    let numeric: String
    if let glyph = Self.fractions.first(where: { abs(count - whole - $0.1) < 0.000001 }) {
      numeric = (whole > 0 ? String(format: "%.0f", whole) : "") + glyph.0
    } else {
      numeric = count.formatted(
        .number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(
          .fractionLength(0...6)))
    }
    guard !unit.isEmpty else { return numeric }
    if localized && String.phoneChinese, let zh = Self.units[unit] { return numeric + zh }
    let suffix = count > 1 ? Self.plurals[unit] ?? unit : unit
    return numeric + " " + suffix
  }

  static func display(_ text: String, scale: Double = 1) -> String {
    guard let amount = Self(text) else { return text.phoneText }
    return amount.formatted(amount.value * scale, localized: true)
  }
}

struct ShoppingItem: Codable, Identifiable {
  let id: UUID
  let name: String
  var quantity: String
  var checked: Bool

  var displayName: String { Ingredient(name: name).phoneName }
  var aisle: String {
    let english = Ingredient.english[name] ?? name
    switch english.lowercased() {
    case "cream", "cream cheese", "butter", "soft butter", "ricotta", "feta", "shredded cheddar",
      "cheese":
      return "Dairy & eggs"
    case "plain wheat bagels", "corn tortillas": return "Bakery"
    case "dill", "basil leaves", "mint leaves", "red onion", "mixed greens", "red cabbage",
      "purple cabbage", "onion", "garlic", "lettuce", "cabbage", "mushrooms":
      return "Produce"
    case "beef", "pork", "shrimp", "fish": return "Protein"
    case "coconut milk", "corn tortilla chips", "basil pesto with pine nuts and parmesan":
      return "Pantry"
    default:
      let photo = PantryItem.photo(for: english)
      return PantryItem.all.first { $0.id == photo }?.aisle ?? "Pantry"
    }
  }
}

@MainActor @Observable
final class ShoppingList {
  private static let key = "phone.shopping.v1"
  private let defaults: UserDefaults
  private(set) var items: [ShoppingItem] {
    didSet { defaults.set(try? JSONEncoder().encode(items), forKey: Self.key) }
  }

  init(defaults: UserDefaults) {
    self.defaults = defaults
    items =
      defaults.data(forKey: Self.key).flatMap {
        try? JSONDecoder().decode([ShoppingItem].self, from: $0)
      } ?? []
  }

  func add(_ recipe: RecipeSummary, servings: Int? = nil) {
    let scale = Double(max(1, servings ?? recipe.baseServings)) / Double(recipe.baseServings)
    var updated = items
    let ingredients = recipe.ingredients ?? []
    for ingredient in ingredients {
      merge(ingredient.name, quantity: ingredient.quantity, scale: scale, into: &updated)
    }
    for name in recipe.extraIngredients ?? []
    where !ingredients.contains(where: {
      $0.name.caseInsensitiveCompare(name) == .orderedSame
    }) {
      merge(name, quantity: "", scale: 1, into: &updated)
    }
    items = updated
  }

  func add(name: String, quantity: String = "") {
    merge(name, quantity: quantity, scale: 1, into: &items)
  }

  private func merge(
    _ raw: String, quantity: String, scale: Double, into result: inout [ShoppingItem]
  ) {
    let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty else { return }
    let text = quantity.trimmingCharacters(in: .whitespacesAndNewlines)
    let amount = IngredientAmount(text)
    for index in result.indices
    where result[index].name.caseInsensitiveCompare(name) == .orderedSame {
      let previous = result[index].quantity
      if let amount, let prior = IngredientAmount(previous), amount.unit == prior.unit {
        result[index].quantity = prior.formatted(prior.value + amount.value * scale)
      } else if text != previous || amount != nil {
        continue
      }
      result[index].checked = false
      return
    }
    result.append(
      ShoppingItem(
        id: UUID(), name: name, quantity: amount.map { $0.formatted($0.value * scale) } ?? text,
        checked: false))
  }

  func toggle(_ id: UUID) {
    guard let index = items.firstIndex(where: { $0.id == id }) else { return }
    items[index].checked.toggle()
  }

  func remove(_ id: UUID) { items.removeAll { $0.id == id } }
}

private struct ShoppingView: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @State private var adding = false
  @State private var name = ""
  @State private var quantity = ""
  let list: ShoppingList

  private var title: String { kitchen.model.text("购物清单", "Shopping list") }

  var body: some View {
    let groups = Dictionary(grouping: list.items, by: \.aisle)
    let aisles = groups.keys.sorted()
    let shareText =
      ([title]
      + aisles.map { aisle in
        let lines = (groups[aisle] ?? []).map { item in
          (item.checked ? "☑ " : "☐ ") + item.displayName + " "
            + IngredientAmount.display(item.quantity)
        }
        return ([aisle.phoneText] + lines).joined(separator: "\n")
      }).joined(separator: "\n\n")
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(title).font(.title2.bold())
        Spacer()
        ShareLink(item: shareText) {
          Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
        }.disabled(list.items.isEmpty)
          .accessibilityLabel(kitchen.model.text("分享清单", "Share list"))
          .accessibilityIdentifier("shopping-share")
        Button {
          name = ""
          quantity = ""
          adding = true
        } label: {
          Image("PhPlusRegular").resizable().scaledToFit().frame(width: 22, height: 22)
            .foregroundStyle(.white).frame(width: 44, height: 44)
            .background(Color.kitchenGreen, in: Circle())
        }.accessibilityLabel(kitchen.model.text("添加食材", "Add item"))
          .accessibilityIdentifier("shopping-add")
      }
      if list.items.isEmpty {
        ContentUnavailableView {
          Label(kitchen.model.text("清单还是空的", "Your list is empty"), systemImage: "basket")
        } description: {
          Text(
            kitchen.model.text(
              "从菜谱添加食材，也可以点加号手动添加。",
              "Add ingredients from a recipe or tap + to enter an item."))
        }
      }
      ForEach(aisles, id: \.self) { aisle in
        Text(aisle.phoneText).font(.headline).foregroundStyle(Color.avocado).padding(.top, 8)
        ForEach(groups[aisle] ?? []) { item in
          HStack(spacing: 4) {
            Button {
              list.toggle(item.id)
            } label: {
              HStack(spacing: 12) {
                Image(systemName: item.checked ? "checkmark.circle.fill" : "circle")
                  .font(.title2).foregroundStyle(Color.avocado)
                Text(item.displayName).strikethrough(item.checked)
                Spacer()
                Text(IngredientAmount.display(item.quantity)).foregroundStyle(.secondary)
              }.frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(item.checked ? .isSelected : [])
              .accessibilityIdentifier("shopping-check-" + item.name)
            Button(role: .destructive) {
              list.remove(item.id)
            } label: {
              Image("PhTrashDuotone").resizable().scaledToFit().frame(width: 20, height: 20)
                .frame(width: 44, height: 44)
            }.accessibilityLabel(
              kitchen.model.text("删除\(item.displayName)", "Delete \(item.displayName)")
            )
            .accessibilityIdentifier("shopping-delete-" + item.name)
          }
          Divider()
        }
      }
    }
    .alert(kitchen.model.text("添加食材", "Add item"), isPresented: $adding) {
      TextField(kitchen.model.text("食材名称", "Ingredient"), text: $name)
        .accessibilityIdentifier("shopping-name")
      TextField(kitchen.model.text("用量（可选）", "Amount (optional)"), text: $quantity)
        .accessibilityIdentifier("shopping-quantity")
      Button("Cancel", role: .cancel) {}
      Button(kitchen.model.text("添加", "Add")) { list.add(name: name, quantity: quantity) }
        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .accessibilityIdentifier("shopping-confirm")
    }
  }
}
