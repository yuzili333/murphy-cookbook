import Foundation
import MurphyCore

struct PantryItem: Identifiable {
  let id: String
  let name: String
  let aisle: String
  init(_ id: String, _ name: String, _ aisle: String = "Produce") {
    self.id = id
    self.name = name
    self.aisle = aisle
  }

  static let all = [
    PantryItem("tomato", "Vine Tomatoes"), PantryItem("egg", "Brown Eggs", "Dairy & eggs"),
    PantryItem("broccoli", "Broccoli"), PantryItem("carrot", "Carrots"),
    PantryItem("chicken", "Cooked Chicken", "Protein"), PantryItem("avocado", "Avocado"),
    PantryItem("pasta", "Pasta", "Pantry"), PantryItem("parmesan", "Parmesan", "Dairy & eggs"),
    PantryItem("corn", "Corn"), PantryItem("spinach", "Spinach"),
    PantryItem("strawberry", "Strawberries"), PantryItem("potato", "Potatoes"),
    PantryItem("bread", "Rye Bread", "Bakery"),
    PantryItem("cucumber", "Cucumber"), PantryItem("banana", "Banana"),
    PantryItem("apple", "Apple"),
    PantryItem("blueberry", "Blueberries"), PantryItem("oats", "Rolled Oats", "Pantry"),
    PantryItem("tofu", "Tofu", "Protein"), PantryItem("beans", "Black Beans", "Pantry"),
    PantryItem("salmon", "Salmon", "Protein"), PantryItem("rice", "Rice", "Pantry"),
    PantryItem("tortilla", "Tortillas", "Bakery"),
    PantryItem("plainYogurt", "Plain Yogurt", "Dairy & eggs"),
    PantryItem("peas", "Peas"), PantryItem("celery", "Celery"), PantryItem("orange", "Orange"),
    PantryItem("lime", "Lime"), PantryItem("milk", "Milk", "Dairy & eggs"),
    PantryItem("mango", "Mango"), PantryItem("lemon", "Lemon"),
    PantryItem("sweetPotato", "Sweet Potato"),
  ]

  static func photo(for name: String) -> String? {
    if let item = all.first(where: { $0.name.phoneText == name }) { return item.id }
    let words = Ingredient.english[name, default: name].lowercased().split(whereSeparator: {
      !$0.isLetter
    })
    if words.contains("sweet") && words.contains(where: { $0.hasPrefix("potato") }) {
      return "sweetPotato"
    }
    if words.contains("yogurt") { return "plainYogurt" }
    if words.contains("blueberries") { return "blueberry" }
    return all.first { item in
      words.contains { word in
        word == item.id || word == item.id + "s" || word == item.id + "es"
          || (item.id == "strawberry" && word == "strawberries")
      }
    }?.id
  }
}

// These recipes ship with the app. Their IDs stay stable across launches and favorite restores.
struct PhoneDish {
  let summary: RecipeSummary
  let photo: String
  let meal: Meal
  var breakfast: Bool { meal == .breakfast }
  let contains: Set<Restriction>
  let tools: String
  let fact: String
  let stepImages: [String]
  let timers: [Int: Int]
  let protein: Bool
  let steps: [CookingStep]

  init(
    _ photo: String, _ name: String, minutes: Int, meal: Meal, contains: Set<Restriction>,
    tools: String, fact: String,
    images: [String] = [], timers: [Int: Int] = [:], protein: Bool = false,
    ingredients: [(String, String)], steps: [(String, String, String?)]
  ) {
    self.photo = photo
    self.meal = meal
    self.contains = contains
    self.tools = tools
    self.fact = fact
    stepImages = images
    self.timers = timers
    self.protein = protein
    summary = RecipeSummary(
      id: "murphy.\(photo)", name: name,
      difficulty: steps.filter { $0.2 != nil }.count > 1 ? "Medium" : "Easy",
      estimatedTimeMinutes: minutes,
      ingredients: ingredients.map { RecipeIngredient(name: $0.0, quantity: $0.1) })
    self.steps = steps.enumerated().map { index, step in
      CookingStep(
        id: "\(photo).\(index)", title: step.0, description: step.1, tip: "",
        riskLevel: step.2 == nil ? "low" : "medium", requiresParentAssist: step.2 != nil,
        parentAction: step.2)
    }
  }

  static let all =
    [
      PhoneDish(
        "pastaDish", "Creamy Tomato Chicken Pasta", minutes: 20, meal: .dinner,
        contains: [.milk, .wheat], tools: "Pot, colander, knife, skillet",
        fact: "The twists in pasta catch tiny pockets of sauce.",
        images: ["rinseTomatoes", "stepPastaDish2", "stepPastaDish3", "stepPastaDish4"],
        protein: true,
        ingredients: [
          ("Cherry tomatoes", "1 cup"), ("Wheat pasta", "5 oz"), ("Cooked chicken", "1 cup"),
          ("Cream", "¼ cup"), ("Grated Parmesan", "2 tbsp"),
        ],
        steps: [
          (
            "Get ready", "Rinse the tomatoes and measure the pasta and cream.",
            "Halve the tomatoes and dice the cooked chicken."
          ),
          (
            "Cook the pasta", "Set out two bowls and measure the Parmesan.",
            "Boil the pasta according to the package directions and drain."
          ),
          (
            "Make the sauce", "Keep clear of the hot pan.",
            "Soften the tomatoes in a skillet. Stir in the cream and chicken, heat through and toss with the pasta."
          ),
          (
            "Serve", "Sprinkle Parmesan over each bowl once it’s safe to touch.",
            "Portion the pasta and let it cool."
          ),
        ]),
      PhoneDish(
        "saladDish", "Chicken + Avocado Crunch Salad", minutes: 10, meal: .lunch, contains: [.milk],
        tools: "Knife, cutting board, salad bowl",
        fact: "Avocados grow on trees and are botanically berries.",
        images: ["stepSaladDish1", "stepSaladDish2", "stepSaladDish3"],
        protein: true,
        ingredients: [
          ("Cooked chicken", "1 cup"), ("Avocado", "1"), ("Mixed greens", "3 cups"),
          ("Red cabbage", "½ cup"), ("Feta", "2 tbsp"), ("Lemon juice", "1 tbsp"),
        ],
        steps: [
          (
            "Prep the greens", "Rinse and dry the greens and cabbage.",
            "Shred the cabbage, cube the avocado and slice the cooked chicken."
          ),
          (
            "Build the salad",
            "Toss the greens and cabbage with lemon juice. Divide between two plates.", nil
          ),
          ("Top and serve", "Add chicken and avocado. Crumble the feta on top.", nil),
        ]),
      PhoneDish(
        "eggsDish", "Scrambled Eggs + Crispy Potatoes", minutes: 15, meal: .breakfast,
        contains: [.eggs, .wheat, .milk], tools: "Knife, whisk, skillet, toaster",
        fact: "Whisking traps bubbles that puff up as eggs cook.",
        images: ["stepEggsDish1", "stepEggsDish2", "stepEggsDish3"], protein: true,
        ingredients: [
          ("Eggs", "4"), ("Cooked potatoes", "1 cup"), ("Wheat bread", "2 slices"),
          ("Butter", "1 tbsp"),
        ],
        steps: [
          (
            "Get ready", "Set out two plates.",
            "Halve the potatoes. Whisk the eggs and wash hands and utensils after handling them."
          ),
          (
            "Crisp the potatoes", "Stay clear of the stove.",
            "Brown the potatoes in half the butter until hot throughout. Toast the bread."
          ),
          (
            "Scramble and serve", "Wait for the plates to cool before eating.",
            "Stir the eggs in the remaining butter until fully set. Serve with potatoes and toast."
          ),
        ]),
      PhoneDish(
        "bagelDish", "Salmon + Cream Cheese Bagels", minutes: 10, meal: .breakfast,
        contains: [.wheat, .milk, .fish], tools: "Knife, toaster, spoon",
        fact: "Bagels get their chewy crust from a quick boil before baking.",
        images: ["stepBagelDish1", "stepBagelDish2"], protein: true,
        ingredients: [
          ("Plain wheat bagels", "2"), ("Cream cheese", "4 tbsp"), ("Cooked salmon", "6 oz"),
          ("Red onion", "¼"),
        ],
        steps: [
          (
            "Prep the bagels", "Measure the cream cheese.",
            "Split and toast the bagels, thinly slice the onion and check the salmon for bones."
          ),
          (
            "Spread and top",
            "Spread cream cheese on the cooled bagels. Top with flaked salmon and onion.", nil
          ),
        ]),
      PhoneDish(
        "riceDish", "Broccoli Chicken Rice Bowls", minutes: 15, meal: .dinner,
        contains: [.soy, .wheat, .sesame], tools: "Knife, steamer, pan",
        fact: "Each broccoli floret is a cluster of tiny unopened flowers.",
        images: ["stepRiceDish1", "stepRiceDish2", "stepRiceDish3"], protein: true,
        ingredients: [
          ("Broccoli", "2 cups"), ("Cooked chicken", "1 cup"), ("Steamed rice", "2 cups"),
          ("Teriyaki sauce", "2 tbsp"),
        ],
        steps: [
          (
            "Prepare", "Rinse the broccoli and measure the sauce.",
            "Cut the broccoli into florets and dice the chicken."
          ),
          (
            "Steam and toss", "Set out two bowls.",
            "Steam the broccoli until tender. Toss it with the cooked chicken and sauce in a pan until hot throughout."
          ),
          (
            "Make the bowls", "Let the bowls cool before mixing.",
            "Divide the rice and chicken mixture between the bowls."
          ),
        ]),
      PhoneDish(
        "sandwichDish", "Cucumber Tea Sandwiches", minutes: 10, meal: .lunch,
        contains: [.wheat, .milk], tools: "Knife, board, spoon",
        fact: "Cucumbers are in the same plant family as melons.",
        images: ["stepSandwichDish1", "stackCucumber", "stepSandwichDish3"],
        ingredients: [
          ("Wheat bread", "4 slices"), ("Cucumber", "½"), ("Cream cheese", "3 tbsp"),
          ("Dill", "1 tsp"),
        ],
        steps: [
          (
            "Get ready", "Rinse the cucumber and dill. Tear the dill into tiny pieces.",
            "Slice the cucumber thinly."
          ),
          (
            "Stack",
            "Spread the cream cheese on the bread. Layer with cucumber and dill and close each sandwich.",
            nil
          ),
          ("Serve", "Arrange the triangles on a plate.", "Cut each sandwich into triangles."),
        ]),
      PhoneDish(
        "yogurt", "Fresh Berry Yogurt Bowls", minutes: 5, meal: .breakfast, contains: [.milk],
        tools: "Strainer, knife, spoon",
        fact: "The tiny specks on a strawberry are individual fruits.",
        images: ["rinseBerries", "layerBerry"],
        ingredients: [
          ("Strawberries", "½ cup"), ("Blueberries", "½ cup"), ("Plain yogurt", "1 cup"),
        ],
        steps: [
          (
            "Rinse the fruit", "Wash and dry the berries.",
            "Remove the stems and slice the strawberries."
          ),
          ("Layer the bowls", "Spoon the yogurt into two bowls and top with berries.", nil),
        ]),
    ] + moreDishes
}

extension RecipeSummary {
  var bundledDish: PhoneDish? { PhoneDish.all.first { $0.summary.id == id } }
  var displayTitle: String {
    if String.phoneChinese { return name.phoneText }
    if name.unicodeScalars.contains(where: { (0x4e00...0x9fff).contains($0.value) }) {
      return englishName ?? name
    }
    return name
  }
  func matches(_ query: String) -> Bool {
    query.isEmpty || name.localizedCaseInsensitiveContains(query)
      || displayTitle.localizedCaseInsensitiveContains(query)
      || ingredients?.contains {
        $0.name.phoneText.localizedCaseInsensitiveContains(query)
          || $0.name.localizedCaseInsensitiveContains(query)
      } == true
  }
}

// Keep stable English identifiers and stored recipes independent of the display language.
extension String {
  private static let chineseBundle = Bundle.main.path(forResource: "zh-Hans", ofType: "lproj")
    .flatMap(Bundle.init(path:))
  static var phoneChinese: Bool { UserDefaults.standard.string(forKey: "murphy.locale") == "zh" }
  var phoneText: String {
    guard String.phoneChinese else { return self }
    return Self.chineseBundle?.localizedString(forKey: self, value: self, table: nil) ?? self
  }
}
