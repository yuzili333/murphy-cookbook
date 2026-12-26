import MurphyCore
import Network
import SwiftUI

enum PhoneTab: Hashable { case home, search, cookbooks }

extension Color {
  static let avocado = Color(
    uiColor: UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 0.68, green: 0.86, blue: 0.60, alpha: 1)
        : UIColor(red: 13 / 255, green: 60 / 255, blue: 44 / 255, alpha: 1)
    })
  static let kitchenCanvas = Color(
    uiColor: UIColor { traits in
      traits.userInterfaceStyle == .dark ? UIColor(white: 0.075, alpha: 1) : .white
    })
  static let lime = Color(red: 207 / 255, green: 242 / 255, blue: 103 / 255)
  static let tomato = Color(red: 0.91, green: 0.29, blue: 0.24)
  static let kitchenGreen = Color(red: 13 / 255, green: 60 / 255, blue: 44 / 255)
}

@MainActor @Observable
final class PhoneKitchen {
  let model: AppModel
  let chat: ChatStore
  let shopping: ShoppingList
  var prefs: KitchenPreferences {
    didSet {
      model.exclusions = prefs.avoid.map(\.rawValue).sorted()
      defaults.set(try? JSONEncoder().encode(prefs), forKey: "phone.preferences.v2")
    }
  }
  private let monitor = NWPathMonitor()
  private(set) var online = !ProcessInfo.processInfo.arguments.contains("-offline")
  private(set) var saving = Set<String>()
  private var didStart = false
  var voiceLocale: String { model.isEnglish ? "en-US" : "zh-CN" }

  func toggle(_ recipe: RecipeSummary) async {
    guard saving.insert(recipe.id).inserted else { return }
    defer { saving.remove(recipe.id) }
    let key = "phone.offline." + recipe.id
    if recipe.bundledDish == nil && !model.isFavorite(recipe.id) {
      if model.recipeDetails[recipe.id] == nil && online {
        detail(recipe)
        await model.waitForDetail(recipe.id)
      }
      guard let full = model.recipeDetails[recipe.id], !full.steps.isEmpty,
        let data = try? JSONEncoder().encode(full)
      else {
        model.errorMessage = model.text(
          "无法下载完整步骤，请联网重试。", "Couldn’t download the directions. Reconnect and try again.")
        return
      }
      defaults.set(data, forKey: key)
    }
    await model.toggleFavorite(recipe)
    if !model.isFavorite(recipe.id) { defaults.removeObject(forKey: key) }
  }
  func startKitchen() {
    guard !didStart else { return }
    didStart = true
    model.exclusions = prefs.avoid.map(\.rawValue).sorted()
    for favorite in model.favorites {
      if let data = defaults.data(forKey: "phone.offline." + favorite.id),
        let saved = try? JSONDecoder().decode(RecipeDetail.self, from: data),
        saved.id == favorite.id
      {
        model.recipeDetails[saved.id] = saved
      }
    }
    if online {
      monitor.pathUpdateHandler = { [weak self] path in
        let connected = path.status == .satisfied
        Task { @MainActor [weak self] in self?.online = connected }
      }
      monitor.start(queue: DispatchQueue(label: "murphy.network"))
    }
    // A saved search is history until the cook explicitly reuses it.
    if !model.activeIngredients.isEmpty { model.createConversation() }
  }

  var zoomID: String?
  var showingHistory = false
  var tab = PhoneTab.home
  var opened: RecipeSummary?
  private(set) var openedServings: Int?
  var recents: [RecipeSummary]
  private(set) var progress: CookingProgress?
  private let defaults: UserDefaults

  init(_ model: AppModel, defaults: UserDefaults = .standard) {
    self.model = model
    self.defaults = defaults
    chat = ChatStore(defaults: defaults)
    shopping = ShoppingList(defaults: defaults)
    prefs =
      defaults.data(forKey: "phone.preferences.v2").flatMap {
        try? JSONDecoder().decode(KitchenPreferences.self, from: $0)
      } ?? KitchenPreferences()
    recents =
      defaults.data(forKey: "phone.recents").flatMap {
        try? JSONDecoder().decode([RecipeSummary].self, from: $0)
      } ?? []
    let saved = defaults.data(forKey: "phone.progress").flatMap {
      try? JSONDecoder().decode(CookingProgress.self, from: $0)
    }
    if let saved, saved.steps.indices.contains(saved.index) {
      if let dish = saved.recipe.bundledDish, dish.steps.indices.contains(saved.index) {
        progress = CookingProgress(
          recipe: dish.summary, steps: dish.steps, index: saved.index, deadline: saved.deadline)
      } else {
        progress = saved
      }
    }
  }

  func saveProgress(_ value: CookingProgress?) {
    if let value {
      guard value.steps.indices.contains(value.index) else { return }
      defaults.set(try? JSONEncoder().encode(value), forKey: "phone.progress")
    } else {
      defaults.removeObject(forKey: "phone.progress")
    }
    progress = value
  }

  func moveStep(by offset: Int) {
    guard var next = progress else { return }
    next.index += offset
    next.deadline = nil
    saveProgress(next)
  }

  func open(_ recipe: RecipeSummary, source: String? = nil, servings: Int? = nil) {
    guard prefs.allows(recipe) else {
      model.errorMessage =
        "This recipe doesn’t match your food settings or has unverified ingredients."
      return
    }
    zoomID = source
    openedServings = servings
    showingHistory = false
    recents.removeAll { $0.id == recipe.id }
    recents.insert(recipe, at: 0)
    recents = Array(recents.prefix(20))
    defaults.set(try? JSONEncoder().encode(recents), forKey: "phone.recents")
    opened = recipe
  }

  func clearRecents() {
    defaults.removeObject(forKey: "phone.recents")
    recents = []
  }

  func detail(_ recipe: RecipeSummary, retry: Bool = false) {
    guard online else { return }
    let source = model.sessions.first { session in
      session.messages.contains { $0.recipes.contains(recipe) }
    }
    model.loadDetail(for: recipe, force: retry, sourceSessionID: source?.id)
  }

  var recipes: [RecipeSummary] {
    var seen = Set<String>()
    return (PhoneDish.all.map(\.summary) + model.favorites.map(\.recipe) + recents)
      .filter { prefs.allows($0) && seen.insert($0.id).inserted }
  }
}

struct PhoneRoot: View {
  @State private var kitchen: PhoneKitchen
  @Namespace private var transition
  @Environment(\.accessibilityReduceMotion) private var reduce

  init(model: AppModel) {
    let isolated = ProcessInfo.processInfo.arguments.contains("-phone-ui-tests")
    let defaults = isolated ? UserDefaults(suiteName: UUID().uuidString) ?? .standard : .standard
    let kitchen = PhoneKitchen(model, defaults: defaults)
    if isolated && !ProcessInfo.processInfo.arguments.contains("-phone-welcome") {
      kitchen.prefs.welcomed = true
    }
    _kitchen = State(initialValue: kitchen)
  }

  var body: some View {
    @Bindable var model = kitchen.model
    @Bindable var kitchen = kitchen
    NavigationStack {
      VStack(spacing: 0) {
        ZStack {
          PhoneHome().phonePage(kitchen.tab == .home)
          PhoneSearch().phonePage(kitchen.tab == .search)
          PhoneLibrary().phonePage(kitchen.tab == .cookbooks)
        }
        .animation(reduce ? nil : .easeOut(duration: 0.18), value: kitchen.tab)
        PhoneNavigation()
      }
      .background(Color.kitchenCanvas)
      .id(model.locale)
      .toolbar(.hidden, for: .navigationBar)
      .navigationDestination(item: $kitchen.opened) { recipe in
        if let source = kitchen.zoomID, !reduce {
          PhoneRecipe(recipe: recipe).navigationTransition(.zoom(sourceID: source, in: transition))
        } else {
          PhoneRecipe(recipe: recipe)
        }
      }
    }
    .environment(kitchen)
    .onAppear { kitchen.startKitchen() }
    .tint(.avocado)
    .environment(\.dishNamespace, transition)
    .fullScreenCover(isPresented: Binding(get: { !kitchen.prefs.welcomed }, set: { _ in })) {
      PhoneWelcome().environment(kitchen)
    }
    .sheet(isPresented: $kitchen.showingHistory) {
      NavigationStack {
        PhoneHistory().toolbar { Button("Done") { kitchen.showingHistory = false } }
      }.environment(kitchen)
    }
    .sheet(item: $model.presentedSheet) { sheet in
      switch sheet {
      case .ingredientKnowledge(let ingredient):
        IngredientKnowledgeView(model: model, ingredient: ingredient)
      case .video(let id):
        if let video = model.recipeVideos[id] {
          NavigationStack { RecipeVideoView(model: model, video: video) }
        }
      case .settings: PhoneProfile().environment(kitchen)
      case .camera, .nameLearning: EmptyView()
      }
    }
    .alert(
      "Something went wrong",
      isPresented: Binding(
        get: { model.errorMessage != nil && model.presentedSheet == nil },
        set: { if !$0 { model.errorMessage = nil } }
      )
    ) {
      Button("OK", role: .cancel) { model.errorMessage = nil }
    } message: {
      Text(model.errorMessage?.phoneText ?? "")
    }
    .onChange(of: model.selectedRecipeID, initial: true) { _, id in
      if let id, let saved = model.favorites.first(where: { $0.id == id }) {
        kitchen.open(saved.recipe)
        model.selectedRecipeID = nil
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: .focusMurphyComposer)) { _ in
      kitchen.opened = nil
      kitchen.tab = .search
    }
  }
}

extension String {
  var nonEmpty: String? { isEmpty ? nil : self }
}

private struct PhoneNavigation: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.accessibilityReduceMotion) private var reduce

  var body: some View {
    HStack(spacing: 0) {
      tab(.home, "Home".phoneText, icon: "HouseLine", id: "home")
      tab(.search, "Chat", icon: "ChatCircleDots", id: "chat")
      tab(.cookbooks, "Cookbooks".phoneText, icon: "BookBookmark", id: "cookbooks")
    }
    .padding(.vertical, 7)
    .background(Color.kitchenCanvas)
    .overlay(alignment: .top) { Divider() }
  }

  private func tab(_ tab: PhoneTab, _ label: String, icon: String, id: String) -> some View {
    let selected = kitchen.tab == tab
    return Button {
      kitchen.tab = tab
    } label: {
      VStack(spacing: 3) {
        Image("Ph" + icon + (selected ? "Fill" : "Duotone")).resizable().scaledToFit()
          .frame(width: 23, height: 23)
          .foregroundStyle(selected ? Color.kitchenGreen : .avocado)
          .frame(width: 54, height: 30)
          .background(selected ? Color.lime : .clear, in: Capsule())
          .animation(reduce ? nil : .snappy, value: selected)
        Text(label).font(.caption2.weight(selected ? .heavy : .semibold))
          .lineLimit(1).minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity, minHeight: 46)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(Color.avocado)
    .accessibilityLabel(label)
    .accessibilityIdentifier("tab-" + id)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

private struct PhoneHome: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var scrolled = false

  var body: some View {
    GeometryReader { proxy in
      let height = max(390, (proxy.size.height + proxy.safeAreaInsets.top) * 0.74)
      TimelineView(.periodic(from: .now, by: 900)) { context in
        let date = kitchen.feedDate(context.date)
        let candidates = kitchen.ranked(on: date)
        ScrollView {
          LazyVStack(spacing: 0) {
            if !candidates.isEmpty {
              FeaturedDishes(
                dishes: Array(candidates.prefix(5)), date: date, visible: !scrolled
              ).frame(height: height)
            } else {
              ContentUnavailableView(
                "No matching picks", systemImage: "fork.knife",
                description: Text(
                  kitchen.model.text(
                    "试试 Chat，或检查你的饮食偏好。", "Try Chat or review your food preferences."))
              )
              .frame(height: height)
            }
            if let progress = kitchen.progress, kitchen.prefs.allows(progress.recipe) {
              Button {
                kitchen.open(progress.recipe)
              } label: {
                Label(
                  "Continue cooking · \(progress.recipe.displayTitle)",
                  systemImage: "play.circle.fill"
                )
                .font(.subheadline.bold()).frame(maxWidth: .infinity).padding()
                .background(Color.avocado.opacity(0.09))
              }.tint(.avocado)
            }
            shelves(candidates, date: date)
          }
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Bool.self) {
          $0.contentOffset.y + $0.contentInsets.top > 48
        } action: { _, value in
          scrolled = value
        }
        .ignoresSafeArea(.container, edges: .top)
        .overlay(alignment: .top) {
          header(frosted: scrolled || candidates.isEmpty)
        }
      }
    }
  }

  private func header(frosted: Bool) -> some View {
    HStack {
      Image("MurphyWordmark").resizable().scaledToFit().frame(width: 114)
        .accessibilityLabel("Murphy")
      Spacer()
      Button {
        kitchen.model.presentedSheet = .settings
      } label: {
        Image("PhSlidersHorizontalRegular").resizable().frame(width: 22, height: 22)
          .frame(width: 39, height: 39)
          .background {
            Circle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark)
              .opacity(frosted ? 0 : 1)
          }
          .frame(width: 44, height: 44)
      }
      .buttonStyle(.plain).accessibilityLabel("My kitchen")
    }
    .padding(.leading, 20).padding(.trailing, 16).padding(.vertical, 6)
    .foregroundStyle(frosted ? Color.avocado : .white)
    .background {
      Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .top).opacity(frosted ? 1 : 0)
    }
    .animation(reduce ? nil : .easeInOut(duration: 0.24), value: frosted)
  }

  @ViewBuilder
  private func shelves(_ candidates: [PhoneDish], date: Date) -> some View {
    let pantry = kitchen.activePantry
    let seasonal = kitchen.seasonalIDs(date)
    DishRail(
      title: "Made with what you have",
      dishes: candidates.filter { !$0.summary.pantryIDs.isDisjoint(with: pantry) })
    DishRail(
      title: "Ready in 20 minutes",
      dishes: candidates.filter { ($0.summary.estimatedTimeMinutes ?? .max) <= 20 })
    DishRail(
      title: "Your favorites",
      dishes: candidates.filter { item in
        kitchen.model.isFavorite(item.summary.id)
          || kitchen.prefs.cooked.contains(where: { $0.id == item.summary.id })
          || kitchen.prefs.ratings[item.summary.id] == true
      })
    DishRail(
      title: "In season",
      dishes: candidates.filter { !$0.summary.pantryIDs.isDisjoint(with: seasonal) })
    DishRail(
      title: "Try something new",
      dishes: candidates.filter { item in
        !kitchen.prefs.cooked.contains(where: { $0.id == item.summary.id })
      })
  }
}

private struct FeaturedDishes: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @Environment(\.scenePhase) private var scenePhase
  @State private var selection: String?
  @State private var paused = false
  let dishes: [PhoneDish]
  let date: Date
  let visible: Bool

  private var autoplay: Bool {
    visible && dishes.count > 1 && !reduce && !voiceOver && !paused && scenePhase == .active
      && kitchen.tab == .home && kitchen.prefs.welcomed && kitchen.opened == nil
      && kitchen.model.presentedSheet == nil && !kitchen.showingHistory
  }

  var body: some View {
    let photos = dishes.map(\.photo)
    GeometryReader { proxy in
      TabView(selection: Binding(get: { selection ?? photos.first ?? "" }, set: { selection = $0 }))
      {
        ForEach(dishes, id: \.photo) { dish in
          FeaturedDish(dish: dish, date: date)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .tag(dish.photo)
        }
      }
      .tabViewStyle(.page(indexDisplayMode: .never))
      .simultaneousGesture(
        DragGesture(minimumDistance: 8).onChanged { drag in
          if abs(drag.translation.width) > abs(drag.translation.height) { paused = true }
        }
      )
      .overlay(alignment: .bottom) {
        if dishes.count > 1 {
          HStack(spacing: 0) {
            ForEach(dishes.indices, id: \.self) { index in
              let dish = dishes[index]
              let current = (selection ?? photos.first) == dish.photo
              Button {
                paused = true
                show(dish.photo)
              } label: {
                Capsule().fill(.white.opacity(current ? 1 : 0.42)).frame(width: 30, height: 4)
                  .frame(width: 36, height: 44).contentShape(Rectangle())
              }
              .accessibilityIdentifier("hero-page-\(index + 1)")
              .accessibilityLabel(dish.summary.displayTitle)
              .accessibilityAddTraits(current ? .isSelected : [])
            }
          }
          .buttonStyle(.plain).padding(.bottom, 4)
        }
      }
    }
    .onChange(of: photos) { _, updated in
      if let selection, !updated.contains(selection) { self.selection = updated.first }
    }
    .task(id: autoplay ? photos : []) {
      guard autoplay else { return }
      while !Task.isCancelled {
        do { try await Task.sleep(for: .seconds(6)) } catch { return }
        let page = selection.flatMap { photos.firstIndex(of: $0) } ?? 0
        show(photos[(page + 1) % photos.count])
      }
    }
  }

  private func show(_ photo: String) {
    withAnimation(reduce ? nil : .easeInOut(duration: 0.42)) { selection = photo }
  }
}

private struct FeaturedDish: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.dishNamespace) private var namespace
  let dish: PhoneDish
  let date: Date

  private var kicker: String {
    let hour = Calendar.current.component(.hour, from: date)
    switch (hour, dish.meal) {
    case (0..<11, .breakfast): return kitchen.model.text("早餐推荐", "BREAKFAST TODAY")
    case (11..<15, .lunch): return kitchen.model.text("午餐推荐", "LUNCH TODAY")
    case (15..<17, .snack): return kitchen.model.text("下午茶", "AFTERNOON SNACK")
    case (17..., .dinner): return kitchen.model.text("今晚推荐", "DINNER TONIGHT")
    default: return "Today’s pick".phoneText.uppercased()
    }
  }

  private var spokenFacts: String {
    let servings = "2 servings".phoneText
    guard let minutes = dish.summary.estimatedTimeMinutes else { return servings }
    return kitchen.model.text("\(minutes) 分钟，\(servings)", "\(minutes) minutes, \(servings)")
  }

  var body: some View {
    let recipe = dish.summary
    let source = "hero-" + dish.photo
    Button {
      kitchen.open(recipe, source: source)
    } label: {
      VStack(alignment: .leading, spacing: 9) {
        Text(kicker).font(.caption2.weight(.heavy)).tracking(1.3)
        Text(recipe.displayTitle).font(.system(size: 41, weight: .bold)).tracking(-1.6)
          .multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.72)
        HStack(spacing: 6) {
          if let minutes = recipe.estimatedTimeMinutes {
            Image("PhClockRegular").resizable().frame(width: 17, height: 17)
            Text("\(minutes) min").padding(.trailing, 5)
          }
          Image("PhUsersRegular").resizable().frame(width: 17, height: 17)
          Text("2 servings")
          Spacer(minLength: 4)
          Image("PhArrowRightRegular").resizable().frame(width: 19, height: 19)
            .foregroundStyle(Color.kitchenGreen)
            .frame(width: 39, height: 39).background(Color.lime, in: Circle())
        }
        .font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
        .padding(.trailing, 46).frame(height: 44)
      }
      .padding(.horizontal, 20).padding(.bottom, 46)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
      .foregroundStyle(.white)
      .background {
        LinearGradient(
          stops: [
            .init(color: .black.opacity(0.56), location: 0),
            .init(color: .clear, location: 0.32),
            .init(color: .black.opacity(0.07), location: 0.45),
            .init(color: .black.opacity(0.84), location: 1),
          ], startPoint: .top, endPoint: .bottom
        )
        .background { Image(dish.photo).resizable().scaledToFill() }
      }
      .clipped()
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(recipe.displayTitle)
    .accessibilityValue(spokenFacts)
    .accessibilityIdentifier("feed-\(dish.photo)")
    .dishSource(source, in: namespace)
    .contextMenu {
      Button("Love it", systemImage: "hand.thumbsup") { kitchen.prefs.ratings[recipe.id] = true }
      Button("Not for us", systemImage: "hand.thumbsdown") {
        kitchen.prefs.ratings[recipe.id] = false
      }
    }
    .overlay(alignment: .bottomTrailing) {
      SaveDish(recipe: recipe).padding(.trailing, 17).padding(.bottom, 46)
    }
  }
}

extension EnvironmentValues {
  @Entry var dishNamespace: Namespace.ID? = nil
}

extension View {
  @ViewBuilder func dishSource(_ id: String, in namespace: Namespace.ID?) -> some View {
    if let namespace { matchedTransitionSource(id: id, in: namespace) } else { self }
  }
}

private struct DishRail: View {
  let title: String
  let dishes: [PhoneDish]
  var body: some View {
    if !dishes.isEmpty {
      VStack(alignment: .leading, spacing: 12) {
        Text(title.phoneText).font(.title2.bold()).tracking(-0.7).foregroundStyle(Color.avocado)
          .padding(.horizontal, 18)
        ScrollView(.horizontal) {
          LazyHStack(alignment: .top, spacing: 14) {
            ForEach(dishes.prefix(8), id: \.photo) { dish in
              RecipeTile(recipe: dish.summary, source: title + dish.photo)
                .containerRelativeFrame(.horizontal, count: 9, span: 4, spacing: 0)
            }
          }.padding(.horizontal)
        }.scrollIndicators(.hidden)
          .accessibilityIdentifier("rail-" + title)
      }.padding(.vertical, 14)
    }
  }
}

extension View {
  fileprivate func phonePage(_ active: Bool) -> some View {
    opacity(active ? 1 : 0).allowsHitTesting(active).accessibilityHidden(!active)
  }
}
