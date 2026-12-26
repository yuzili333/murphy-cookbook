import MurphyCore

enum Meal: String, Codable, CaseIterable {
  case breakfast = "Breakfast"
  case lunch = "Lunch"
  case dinner = "Dinner"
  case snack = "Snacks"
  case dessert = "Desserts"
  case drink = "Drinks"
}

enum Restriction: String, Codable, CaseIterable {
  case milk = "Milk"
  case eggs = "Eggs"
  case wheat = "Wheat"
  case fish = "Fish"
  case peanuts = "Peanuts"
  case nuts = "Tree nuts"
  case soy = "Soy"
  case sesame = "Sesame"
  case shellfish = "Shellfish"
  case coconut = "Coconut"
}

extension PhoneDish {
  static let moreDishes: [PhoneDish] = [
    PhoneDish(
      "bananaOats", "Banana Cinnamon Oats", minutes: 10, meal: .breakfast, contains: [.milk],
      tools: "Saucepan, spoon, knife",
      fact: "Rolled oats are oat kernels pressed flat so they cook faster.",
      images: ["stirOats", "topOats"], timers: [0: 300],
      ingredients: [
        ("Rolled oats", "1 cup"), ("Milk", "2 cups"), ("Banana", "1"), ("Cinnamon", "¼ tsp"),
      ],
      steps: [
        (
          "Stir the oats", "Measure the oats and milk.",
          "Simmer together for about 5 minutes, stirring until creamy. Divide into bowls."
        ),
        (
          "Make a swirl", "Peel the banana. Once cool, top the oats with banana and cinnamon.",
          "Slice the banana and check that the oats have cooled."
        ),
      ]),
    PhoneDish(
      "berryToast", "Strawberry Ricotta Toast", minutes: 8, meal: .breakfast,
      contains: [.wheat, .milk],
      tools: "Toaster, knife, spoon", fact: "Ricotta means cooked again in Italian.",
      images: ["stepBerryToast1", "stepBerryToast2"],
      ingredients: [("Wheat bread", "2 slices"), ("Strawberries", "1 cup"), ("Ricotta", "½ cup")],
      steps: [
        ("Get ready", "Wash and dry the berries.", "Toast the bread and slice the berries."),
        (
          "Make a pattern", "Spread ricotta over the cooled toast. Arrange the berries in rows.",
          nil
        ),
      ]),
    PhoneDish(
      "eggTacos", "Sunny Egg Tacos", minutes: 15, meal: .breakfast, contains: [.eggs, .milk],
      tools: "Skillet, whisk, knife", fact: "A soft tortilla can act like an edible plate.",
      images: ["stepEggTacos1", "stepEggTacos2", "stepEggTacos3"],
      ingredients: [
        ("Corn tortillas", "4"), ("Eggs", "4"), ("Avocado", "1"), ("Feta", "2 tbsp"),
        ("Olive oil", "1 tsp"),
      ],
      steps: [
        (
          "Get ready", "Put two tortillas on each plate.",
          "Halve and pit the avocado. Whisk the eggs, then wash hands and utensils."
        ),
        (
          "Scramble", "Scoop the avocado into a bowl and mash it.",
          "Heat oil in a skillet and stir the eggs until fully set. Let them cool."
        ),
        ("Fold", "Fill each tortilla with avocado, feta and egg. Fold in half.", nil),
      ]),
    PhoneDish(
      "beanBowl", "Black Bean Confetti Bowls", minutes: 10, meal: .lunch, contains: [],
      tools: "Strainer, spoon, knife", fact: "Black beans grow inside long pods.",
      images: ["stepBeanBowl1", "stepBeanBowl2"],
      ingredients: [
        ("Steamed rice", "2 cups"), ("Cooked black beans", "1 cup"), ("Cooked corn", "½ cup"),
        ("Cherry tomatoes", "½ cup"), ("Lime juice", "1 tbsp"),
      ],
      steps: [
        ("Rinse", "Rinse the beans and tomatoes separately.", "Quarter the tomatoes."),
        (
          "Add color",
          "Divide the rice between two bowls. Add beans, corn and tomatoes. Toss with lime juice.",
          nil
        ),
      ]),
    PhoneDish(
      "pinwheels", "Rainbow Hummus Rolls", minutes: 10, meal: .lunch, contains: [.wheat, .sesame],
      tools: "Grater, knife, spoon",
      fact: "The orange color in carrots comes from a pigment called carotene.",
      images: ["stepPinwheels1", "stepPinwheels2"],
      ingredients: [
        ("Wheat tortillas", "2"), ("Hummus", "½ cup"), ("Carrot", "1"), ("Cucumber", "½"),
      ],
      steps: [
        (
          "Get ready", "Wash the veggies. Spread hummus over both tortillas.",
          "Grate the carrot and slice cucumber into thin strips."
        ),
        (
          "Roll tight", "Scatter veggies across each tortilla. Roll up snugly.",
          "Slice each roll into pinwheels."
        ),
      ]),
    PhoneDish(
      "peaPasta", "Green Pea Pesto Shells", minutes: 20, meal: .lunch,
      contains: [.wheat, .milk, .nuts],
      tools: "Pot, colander, spoon", fact: "Pasta shells are called conchiglie in Italian.",
      images: ["stepPeaPasta1", "stepPeaPasta2"],
      ingredients: [
        ("Wheat pasta shells", "5 oz"), ("Green peas", "1 cup"),
        ("Basil pesto with pine nuts and Parmesan", "3 tbsp"),
      ],
      steps: [
        (
          "Cook the shells", "Measure the pesto into a big bowl.",
          "Cook pasta and peas according to their packages. Drain and let cool slightly."
        ),
        ("Toss", "Once a grown-up says it’s cool enough, mix the shells and peas with pesto.", nil),
      ]),
    PhoneDish(
      "beanSoup", "Tomato + White Bean Soup", minutes: 15, meal: .lunch, contains: [],
      tools: "Pot, spoon, ladle", fact: "Mashed beans make soup creamy without adding cream.",
      images: ["stepBeanSoup1", "stepBeanSoup2", "stepBeanSoup3"],
      timers: [1: 600],
      ingredients: [
        ("Cooked white beans", "1 cup"), ("Crushed tomatoes", "2 cups"), ("Water", "½ cup"),
        ("Basil leaves", "4"),
      ],
      steps: [
        ("Mash", "Use a fork to crush half the beans. Rinse and tear the basil.", nil),
        (
          "Simmer", "Set out two bowls on a mat.",
          "Simmer all the beans, tomatoes and water for 10 minutes. Ladle into bowls and cool."
        ),
        ("Finish", "Sprinkle the basil on top.", nil),
      ]),
    PhoneDish(
      "salmonTacos", "Salmon Crunch Tacos", minutes: 12, meal: .dinner, contains: [.fish],
      tools: "Knife, cutting board, fork", fact: "Lime juice can turn purple cabbage bright pink.",
      images: ["stepSalmonTacos1", "stepSalmonTacos2"],
      protein: true,
      ingredients: [
        ("Cooked salmon", "6 oz"), ("Corn tortillas", "4"), ("Purple cabbage", "1 cup"),
        ("Lime juice", "1 tbsp"),
      ],
      steps: [
        (
          "Prep", "Rinse the cabbage and set out tortillas.",
          "Shred the cabbage. Check the cooked salmon for bones and remove them."
        ),
        (
          "Fill",
          "Mix cabbage with lime juice. Flake salmon with a fork. Divide both among tortillas.", nil
        ),
      ]),
    PhoneDish(
      "spinachMelt", "Spinach Quesadillas", minutes: 12, meal: .dinner, contains: [.milk, .wheat],
      tools: "Skillet, spatula, knife", fact: "Queso means cheese in Spanish.",
      images: ["foldMelt", "toastMelt"], timers: [1: 120],
      ingredients: [
        ("Wheat tortillas", "2"), ("Baby spinach", "1 cup"), ("Shredded cheddar", "½ cup"),
      ],
      steps: [
        (
          "Fill and fold",
          "Wash and dry spinach. Put spinach and cheese on half of each tortilla. Fold over.", nil
        ),
        (
          "Toast each side", "Set out plates away from the stove.",
          "Toast in a skillet for about 2 minutes per side until melted. Slice into wedges and cool."
        ),
      ]),
    PhoneDish(
      "tofuRice", "Golden Tofu Bowls", minutes: 20, meal: .dinner, contains: [.soy, .sesame],
      tools: "Knife, skillet, spatula", fact: "Tofu starts out as soy milk.",
      images: ["stepTofuRice1", "stepTofuRice2", "stepTofuRice3"], protein: true,
      ingredients: [
        ("Firm tofu", "10 oz"), ("Carrot", "1"), ("Broccoli", "1 cup"), ("Steamed rice", "2 cups"),
        ("Olive oil", "2 tsp"), ("Water", "3 tbsp"), ("Sesame seeds", "1 tsp"),
      ],
      steps: [
        (
          "Get ready", "Rinse the veggies and pat tofu dry.",
          "Cube tofu and cut vegetables into small pieces."
        ),
        (
          "Brown the tofu", "Set out two bowls.",
          "Brown tofu in oil. Stir in vegetables and water. Cover and cook until tender and hot throughout."
        ),
        (
          "Serve", "Wait for the bowls to cool before mixing.",
          "Top rice with tofu, vegetables and sesame seeds and check the temperature."
        ),
      ]),
    PhoneDish(
      "sweetBoat", "Sweet Potato Boats", minutes: 45, meal: .dinner, contains: [],
      tools: "Fork, baking tray, oven mitts, knife",
      fact: "A sweet potato is the storage root of its plant.",
      images: ["stepSweetBoat1", "stepSweetBoat2"], timers: [0: 2400],
      ingredients: [
        ("Small sweet potatoes", "2"), ("Cooked black beans", "1 cup"), ("Cooked corn", "½ cup"),
      ],
      steps: [
        (
          "Scrub", "Scrub the potatoes under running water.",
          "Pierce with a fork. Bake on a tray at 400°F for about 40 minutes until soft."
        ),
        (
          "Load the boats", "Mix the beans and corn in a bowl.",
          "Split potatoes, add filling, heat until hot throughout and let cool before serving."
        ),
      ]),
    PhoneDish(
      "appleDip", "Apple Dippers", minutes: 5, meal: .snack, contains: [.milk],
      tools: "Knife, small bowl, spoon", fact: "Cinnamon comes from the inner bark of a tree.",
      images: ["stepAppleDip1", "stepAppleDip2"],
      ingredients: [("Red apple", "1"), ("Plain yogurt", "½ cup"), ("Cinnamon", "¼ tsp")],
      steps: [
        ("Mix the dip", "Stir cinnamon into yogurt and share between two cups.", nil),
        (
          "Dip", "Rinse the apple. Dip each slice into your cup.",
          "Core the apple and cut into thin wedges."
        ),
      ]),
    PhoneDish(
      "cucumberCoins", "Crunchy Cucumber Coins", minutes: 10, meal: .snack, contains: [.sesame],
      tools: "Knife, grater, spoon", fact: "Hummus gets its creamy texture from blended chickpeas.",
      images: ["prepCoins", "spreadCoins"],
      ingredients: [("Cucumber", "1"), ("Hummus", "⅓ cup"), ("Carrot", "1")],
      steps: [
        (
          "Prep the coins", "Wash and dry the veggies.",
          "Slice cucumber into thick rounds and grate the carrot."
        ),
        ("Decorate", "Add a little hummus to each round. Sprinkle with carrot.", nil),
      ]),
    PhoneDish(
      "oatBites", "Coconut Oat Bites", minutes: 20, meal: .snack, contains: [.peanuts, .coconut],
      tools: "Mixing bowl, spoon, plate", fact: "Peanuts grow underground.",
      images: ["stepOatBites1", "stepOatBites2"], timers: [1: 600],
      ingredients: [
        ("Ready-to-eat toasted oats", "½ cup"), ("Smooth peanut butter", "¼ cup"),
        ("Maple syrup", "1 tbsp"), ("Shredded coconut", "2 tbsp"),
      ],
      steps: [
        ("Mix", "Mix the oats, peanut butter and syrup until sticky.", nil),
        ("Roll", "Roll into small bites. Coat in coconut and chill for 10 minutes.", nil),
      ]),
    PhoneDish(
      "cornSalsa", "Corn + Avocado Scoops", minutes: 10, meal: .snack, contains: [],
      tools: "Knife, bowl, spoon", fact: "Each tiny thread of corn silk connects to a kernel.",
      images: ["stepCornSalsa1", "stepCornSalsa2"],
      ingredients: [
        ("Cooked corn", "½ cup"), ("Avocado", "½"), ("Tomato", "1"), ("Lime juice", "1 tbsp"),
        ("Corn tortilla chips", "2 handfuls"),
      ],
      steps: [
        (
          "Get ready", "Rinse the tomato. Measure corn and lime into a bowl.",
          "Dice tomato and avocado, removing the pit."
        ),
        ("Scoop", "Fold the tomato and avocado into the corn. Scoop with chips.", nil),
      ]),
    PhoneDish(
      "celeryBoats", "Ants on a Log", minutes: 5, meal: .snack, contains: [.milk],
      tools: "Knife, spoon", fact: "A raisin is a dried grape.",
      images: ["stepCeleryBoats1", "stepCeleryBoats2"],
      ingredients: [("Celery stalks", "2"), ("Cream cheese", "3 tbsp"), ("Raisins", "2 tbsp")],
      steps: [
        (
          "Make logs", "Rinse the celery. Pat it dry.",
          "Trim celery and cut each stalk into short sticks."
        ),
        ("Line up the ants", "Fill the grooves with cream cheese. Add a row of raisins.", nil),
      ]),
    PhoneDish(
      "cocoaCream", "Chocolate Banana Scoops", minutes: 8, meal: .dessert, contains: [.milk, .soy],
      tools: "Food processor, scoop", fact: "Cocoa powder comes from cacao seeds.",
      images: ["stepCocoaCream1", "stepCocoaCream2"],
      ingredients: [
        ("Frozen banana slices", "2 cups"), ("Cocoa powder", "2 tbsp"), ("Milk", "¼ cup"),
        ("Dark chocolate chips", "1 tbsp"),
      ],
      steps: [
        (
          "Blend", "Measure the ingredients into separate cups.",
          "Process frozen banana, cocoa and milk until smooth. Unplug, remove blade and portion."
        ),
        ("Top", "Sprinkle the chocolate chips over both bowls.", nil),
      ]),
    PhoneDish(
      "berryBark", "Frozen Berry Yogurt Bark", minutes: 190, meal: .dessert, contains: [.milk],
      tools: "Tray, parchment, knife, spoon",
      fact: "Small ice crystals make frozen yogurt feel smooth.",
      images: ["stepBerryBark1", "stepBerryBark2", "stepBerryBark3"], timers: [1: 10800],
      ingredients: [
        ("Plain yogurt", "1 cup"), ("Strawberries", "½ cup"), ("Blueberries", "¼ cup"),
      ],
      steps: [
        (
          "Spread", "Rinse the fruit. Spread yogurt on a small lined tray.",
          "Slice strawberries and halve blueberries."
        ),
        ("Freeze", "Scatter berries on top. Freeze for about 3 hours until firm.", nil),
        (
          "Break", "Let pieces soften a little before eating.", "Break the sheet into small pieces."
        ),
      ]),
    PhoneDish(
      "appleCrisp", "Warm Apple Crumble", minutes: 35, meal: .dessert, contains: [.milk],
      tools: "Knife, small baking dish, oven mitts",
      fact: "Different apple varieties soften at different speeds.",
      images: ["stepAppleCrisp1", "stepAppleCrisp2"], timers: [1: 1500],
      ingredients: [
        ("Apples", "2"), ("Rolled oats", "½ cup"), ("Soft butter", "2 tbsp"), ("Cinnamon", "½ tsp"),
      ],
      steps: [
        (
          "Make crumbs", "Wash apples. Rub oats, butter and cinnamon together with clean fingers.",
          "Heat oven to 375°F. Core and dice apples into a baking dish."
        ),
        (
          "Bake", "Scatter the crumbs over the apples before baking.",
          "Bake about 25 minutes until soft and golden. Cool before serving."
        ),
      ]),
    PhoneDish(
      "mangoChia", "Mango Chia Cups", minutes: 130, meal: .dessert, contains: [.coconut],
      tools: "Bowl, whisk, two cups, knife",
      fact: "Chia seeds form a gel when they soak up liquid.",
      images: ["stepMangoChia1", "stepMangoChia2"], timers: [0: 7200],
      ingredients: [("Coconut milk", "1 cup"), ("Chia seeds", "3 tbsp"), ("Mango", "1")],
      steps: [
        (
          "Soak",
          "Whisk chia into coconut milk. Stir again after 5 minutes. Chill for at least 2 hours until fully soaked and thick.",
          nil
        ),
        (
          "Add sunshine", "Spoon pudding into two cups. Add mango cubes.",
          "Peel and dice the mango, discarding the pit."
        ),
      ]),
    PhoneDish(
      "pinkShake", "Strawberry Banana Smoothie", minutes: 5, meal: .drink, contains: [.milk],
      tools: "Blender, knife, glasses",
      fact: "Blending traps tiny bubbles that make your drink frothy.",
      images: ["fillBlender", "pourShake"],
      ingredients: [("Strawberries", "1 cup"), ("Banana", "1"), ("Cold milk", "1 cup")],
      steps: [
        (
          "Get ready", "Rinse strawberries. Peel and break the banana into pieces.",
          "Hull berries and put the fruit and milk into the blender."
        ),
        ("Blend", "Set out two glasses.", "Secure the lid, blend until smooth, unplug and pour."),
      ]),
    PhoneDish(
      "mintWater", "Cucumber Lime Cooler", minutes: 15, meal: .drink, contains: [],
      tools: "Knife, pitcher, spoon", fact: "Gently pressing mint leaves releases fragrant oils.",
      images: ["stepMintWater1", "stepMintWater2"],
      timers: [1: 600],
      ingredients: [
        ("Cucumber", "¼"), ("Lime", "½"), ("Mint leaves", "6"), ("Cold water", "2 cups"),
      ],
      steps: [
        ("Rinse", "Rinse cucumber, lime and mint.", "Slice cucumber and lime into thin rounds."),
        (
          "Infuse", "Press mint with a spoon. Stir everything into water and chill for 10 minutes.",
          nil
        ),
      ]),
    PhoneDish(
      "sunshine", "Mango Orange Sunshine", minutes: 8, meal: .drink, contains: [],
      tools: "Blender, knife, glasses", fact: "Mangoes have one large, flat pit inside.",
      images: ["stepSunshine1", "stepSunshine2"],
      ingredients: [("Mango", "1"), ("Orange juice", "1 cup"), ("Cold water", "½ cup")],
      steps: [
        (
          "Measure", "Measure the juice and water in a jug.",
          "Peel the mango, remove the pit and cube the fruit."
        ),
        (
          "Mix", "Set out two glasses.",
          "Add everything to the blender, secure lid, blend until smooth, unplug and serve."
        ),
      ]),
  ]
}
