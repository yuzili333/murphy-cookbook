import MurphyCore
import SwiftUI

struct KitchenPreferences: Codable {
  var welcomed = false
  var tastes = Set<Meal>()
  var avoid = Set<Restriction>()
  var autoRead = false
  var ratings = [String: Bool]()
  var cooked = [RecipeSummary]()
  var total = 0
  var breakfasts = 0
  var vegetables = Set<String>()

  func allows(_ recipe: RecipeSummary) -> Bool {
    guard !avoid.isEmpty else { return true }
    if let dish = recipe.bundledDish {
      return dish.summary == recipe && dish.contains.isDisjoint(with: avoid)
    }
    guard recipe.id.hasPrefix("recipe_gen_"), let checked = recipe.verifiedExclusions,
      let ingredients = recipe.ingredients, !ingredients.isEmpty,
      recipe.extraIngredients?.isEmpty == true
    else { return false }
    return Set(avoid.map(\.rawValue)).isSubset(of: Set(checked))
  }

  mutating func finish(_ recipe: RecipeSummary) {
    total += 1
    if recipe.bundledDish?.breakfast == true { breakfasts += 1 }
    let veggieIDs = Set([
      "tomato", "carrot", "broccoli", "spinach", "cucumber", "corn", "potato", "peas", "celery",
      "sweetPotato",
    ])
    vegetables.formUnion(recipe.pantryIDs.intersection(veggieIDs))
    cooked.removeAll { $0.id == recipe.id }
    cooked.insert(recipe, at: 0)
    cooked = Array(cooked.prefix(60))
  }

  mutating func resetLearning() {
    ratings.removeAll()
    cooked.removeAll()
    total = 0
    breakfasts = 0
    vegetables.removeAll()
  }
}

extension RecipeSummary {
  var pantryIDs: Set<String> {
    Set((ingredients ?? []).compactMap { PantryItem.photo(for: $0.name) })
  }
}

extension PhoneKitchen {
  func feedDate(_ now: Date) -> Date {
    #if DEBUG
      // Fix the clock, not the ordering algorithm, for repeatable UI captures.
      if ProcessInfo.processInfo.arguments.contains("-phone-ui-tests") {
        return Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 6, hour: 18))
          ?? now
      }
    #endif
    return now
  }

  var activePantry: Set<String> {
    Set(model.activeIngredients.compactMap { PantryItem.photo(for: $0.phoneName) })
  }
  var allowedDishes: [PhoneDish] { PhoneDish.all.filter { prefs.allows($0.summary) } }

  func seasonalIDs(_ date: Date) -> Set<String> {
    switch Calendar.current.component(.month, from: date) {
    case 3...5: ["peas", "spinach", "strawberry"]
    case 6...8: ["tomato", "blueberry", "corn", "cucumber"]
    case 9...11: ["apple", "sweetPotato", "carrot"]
    default: ["orange", "broccoli", "potato", "lemon"]
    }
  }

  func ranked(on date: Date) -> [PhoneDish] {
    let pantry = activePantry
    let seasonal = seasonalIDs(date)
    let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 0
    let favorites = Set(model.favorites.map(\.id))
    let cooked = Set(prefs.cooked.map(\.id))
    let liked = PhoneDish.all.filter { prefs.ratings[$0.summary.id] == true }
    let disliked = PhoneDish.all.filter { prefs.ratings[$0.summary.id] == false }
    let lovedFoods = Set(liked.flatMap { $0.summary.pantryIDs })
    let avoidedFoods = Set(disliked.flatMap { $0.summary.pantryIDs })
    let hour = Calendar.current.component(.hour, from: date)
    let meal: Meal = hour < 11 ? .breakfast : hour < 15 ? .lunch : hour < 17 ? .snack : .dinner
    let eligible = allowedDishes.filter { prefs.ratings[$0.summary.id] != false }
    return eligible.enumerated().map { index, dish -> (PhoneDish, Int) in
      let ids = dish.summary.pantryIDs
      var score = ids.intersection(pantry).count * 30
      score += prefs.tastes.contains(dish.meal) ? 16 : 0
      score += dish.meal == meal ? 12 : 0
      score += ids.isDisjoint(with: seasonal) ? 0 : 4
      score += favorites.contains(dish.summary.id) ? 5 : 0
      score += cooked.contains(dish.summary.id) ? 3 : 0
      score += ids.intersection(lovedFoods).count * 4 - ids.intersection(avoidedFoods).count * 3
      score += (day * 7 + index * 13) % 11
      return (dish, score)
    }.sorted { $0.1 > $1.1 }.map(\.0)
  }
}

struct KitchenButton: View {
  let title: String
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      Text(title.phoneText).font(.headline).frame(maxWidth: .infinity, minHeight: 28)
    }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
      .tint(Color.kitchenGreen).foregroundStyle(.white)
  }
}

struct PhoneWelcome: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var page = 0
  private let titles = ["What do you love eating?", "Anything to avoid?", "Ready to cook?"]
  var body: some View {
    @Bindable var kitchen = kitchen
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        if page > 0 {
          Button {
            page -= 1
          } label: {
            Image("PhArrowLeftRegular").resizable().scaledToFit().frame(width: 24, height: 24)
              .frame(width: 44, height: 44)
          }.accessibilityLabel("Back")
        } else {
          Image("MurphyMascot").resizable().scaledToFit().frame(width: 44, height: 44)
            .accessibilityHidden(true)
        }
        ProgressView(value: Double(page + 1), total: 3).tint(.avocado)
        Button("Skip") { kitchen.prefs.welcomed = true }.padding(.leading).frame(minHeight: 44)
      }.padding(.horizontal).frame(minHeight: 44)
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          Text(titles[page].phoneText).font(.largeTitle.bold()).foregroundStyle(Color.avocado)
            .accessibilityAddTraits(.isHeader)
          switch page {
          case 0:
            Text("Pick your favorites. You can change them later.").foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 144), spacing: 14)], spacing: 18) {
              ForEach(Meal.allCases, id: \.self) { meal in
                let selected = kitchen.prefs.tastes.contains(meal)
                Button {
                  if selected {
                    kitchen.prefs.tastes.remove(meal)
                  } else {
                    kitchen.prefs.tastes.insert(meal)
                  }
                } label: {
                  VStack(alignment: .leading, spacing: 8) {
                    Color.clear.aspectRatio(1.27, contentMode: .fit).overlay {
                      Image(cover(meal)).resizable().scaledToFill().accessibilityHidden(true)
                    }
                    .clipShape(.rect(cornerRadius: 18))
                    .overlay(alignment: .topTrailing) {
                      Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title2).foregroundStyle(selected ? Color.kitchenGreen : .gray)
                        .background(selected ? Color.lime : .white, in: Circle()).padding(9)
                        .accessibilityHidden(true)
                    }
                    Text(meal.rawValue.phoneText).font(.headline)
                  }
                }.buttonStyle(.plain).accessibilityLabel(meal.rawValue.phoneText)
                  .accessibilityAddTraits(selected ? .isSelected : [])
              }
            }
          case 1:
            Text(
              "Ask a grown-up to choose any foods to avoid. Always check ingredients and labels together."
            )
            ForEach(Restriction.allCases, id: \.self) { item in
              AvoidToggle(item: item)
              Divider()
            }
          default:
            if let dish = kitchen.allowedDishes.first {
              FoodPhoto(recipe: dish.summary, aspect: 1.35).clipShape(.rect(cornerRadius: 22))
            } else {
              Image("MurphyMascot").resizable().scaledToFit().frame(height: 148)
                .frame(maxWidth: .infinity).accessibilityHidden(true)
            }
            Text("You’re the chef.").font(.title.bold())
            Text(
              "Wash your hands, invite a grown-up and choose your first recipe. Look for the raised hand when it’s their turn."
            )
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).id(page)
      }
      KitchenButton(title: page == 2 ? "Explore recipes" : "Continue") {
        if page == 2 { kitchen.prefs.welcomed = true } else { page += 1 }
      }.padding(.horizontal).padding(.bottom, 8)
    }.tint(.avocado).background(Color.kitchenCanvas)
      .animation(reduce ? nil : .snappy, value: page).interactiveDismissDisabled()
  }

  private func cover(_ meal: Meal) -> String {
    switch meal {
    case .breakfast: "berryToast"
    case .lunch: "pinwheels"
    case .dinner: "pastaDish"
    case .snack: "appleDip"
    case .dessert: "berryBark"
    case .drink: "sunshine"
    }
  }
}

private struct AvoidToggle: View {
  @Environment(PhoneKitchen.self) private var kitchen
  let item: Restriction
  var body: some View {
    Toggle(
      item.rawValue.phoneText,
      isOn: Binding(
        get: { kitchen.prefs.avoid.contains(item) },
        set: { enabled in
          if enabled { kitchen.prefs.avoid.insert(item) } else { kitchen.prefs.avoid.remove(item) }
        })
    ).tint(.kitchenGreen)
  }
}

struct PhoneProfile: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.dismiss) private var dismiss
  @State private var clear = false
  var body: some View {
    @Bindable var kitchen = kitchen
    NavigationStack {
      Form {
        Section {
          Picker(
            "Language",
            selection: Binding(get: { kitchen.model.locale }, set: { kitchen.model.setLocale($0) })
          ) {
            Text(verbatim: "English").tag(AppLocale.en)
            Text(verbatim: "简体中文").tag(AppLocale.zh)
          }.accessibilityIdentifier("phone-language")
          Toggle("Read steps aloud", isOn: $kitchen.prefs.autoRead)
        }
        Section {
          NavigationLink {
            List { ForEach(Restriction.allCases, id: \.self) { AvoidToggle(item: $0) } }
              .navigationTitle("Foods to avoid")
          } label: {
            LabeledContent(
              "Foods to avoid",
              value: kitchen.prefs.avoid.map { $0.rawValue.phoneText }.sorted().joined(
                separator: ", "
              ).nonEmpty
                ?? "Not set".phoneText)
          }
          NavigationLink("Favorite meals") {
            List(Meal.allCases, id: \.self) { meal in
              Toggle(
                meal.rawValue.phoneText,
                isOn: Binding(
                  get: { kitchen.prefs.tastes.contains(meal) },
                  set: { on in
                    if on {
                      kitchen.prefs.tastes.insert(meal)
                    } else {
                      kitchen.prefs.tastes.remove(meal)
                    }
                  }))
            }.navigationTitle("Favorite meals")
          }
        } header: {
          Text("Choose with a grown-up")
        } footer: {
          Text(
            "Exclusions help filter recipes, but may miss ingredients. Always verify every ingredient and package label with a grown-up."
          )
        }
        Section("On this iPhone") {
          LabeledContent("Times cooked", value: String(kitchen.prefs.total))
          NavigationLink("Recipe feedback") {
            List {
              ForEach(
                PhoneDish.all.filter { kitchen.prefs.ratings[$0.summary.id] != nil }, id: \.photo
              ) { dish in
                Button {
                  kitchen.prefs.ratings[dish.summary.id] = nil
                } label: {
                  Label(
                    dish.summary.displayTitle,
                    systemImage: kitchen.prefs.ratings[dish.summary.id] == true
                      ? "heart.fill" : "hand.thumbsdown")
                }
              }
              Text("Tap a recipe to remove your feedback.").foregroundStyle(.secondary)
            }.navigationTitle("Recipe feedback")
          }
          Button("Clear learning history", role: .destructive) { clear = true }
          Text(
            kitchen.model.text(
              "购物清单、烹饪记录和偏好保存在此 iPhone 上。联网提问时，发送的文字、图片、语音和相关菜谱会提交给菜谱服务。",
              "Your shopping list, cooking history and preferences stay on this iPhone. Online requests send your messages, photos, voice recordings and relevant recipes to the recipe service."
            )
          ).font(.footnote).foregroundStyle(.secondary)
        }
      }.tint(.avocado).navigationTitle("My kitchen").toolbar {
        Button(kitchen.model.text("完成", "Done")) { dismiss() }
      }
      .confirmationDialog(
        "Clear recent views, cooking history, achievements and feedback? Your favorites and food exclusions will stay.",
        isPresented: $clear, titleVisibility: .visible
      ) {
        Button("Clear learning history", role: .destructive) {
          kitchen.clearRecents()
          kitchen.prefs.resetLearning()
        }
      }
    }
  }
}
