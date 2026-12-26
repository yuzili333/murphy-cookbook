import AVFoundation
import MurphyCore
import SwiftUI

extension Ingredient {
  var phoneName: String { String.phoneChinese ? name.phoneText : (Self.english[name] ?? name) }
  static let english = [
    "番茄": "Tomato", "西红柿": "Tomato", "鸡蛋": "Egg", "鸡肉": "Chicken", "鸡胸肉": "Chicken breast",
    "西兰花": "Broccoli", "胡萝卜": "Carrot", "土豆": "Potato", "牛油果": "Avocado", "牛肉": "Beef",
    "面包": "Bread", "玉米": "Corn", "草莓": "Strawberry", "菠菜": "Spinach", "意大利面": "Pasta",
    "米饭": "Rice", "大米": "Rice", "面条": "Noodles", "豆腐": "Tofu", "虾仁": "Shrimp", "虾": "Shrimp",
    "洋葱": "Onion", "生菜": "Lettuce", "青菜": "Greens", "黄瓜": "Cucumber", "牛奶": "Milk",
    "奶酪": "Cheese", "猪肉": "Pork", "三文鱼": "Salmon", "鱼": "Fish", "白菜": "Cabbage",
    "大蒜": "Garlic", "苹果": "Apple", "葱": "Scallions", "青椒": "Green pepper", "南瓜": "Pumpkin",
    "香蕉": "Banana", "蘑菇": "Mushrooms", "酸奶": "Yogurt", "橙子": "Orange", "盐": "Salt",
    "酱油": "Soy sauce", "食用油": "Cooking oil", "面粉": "Flour", "黄油": "Butter",
    "油菜": "Bok choy",
    "小白菜": "Baby bok choy",
    "菜心": "Choy sum",
    "芦笋": "Asparagus",
    "春笋": "Spring bamboo shoots",
    "莴笋": "Celtuce",
    "豌豆": "Peas",
    "荷兰豆": "Snow peas",
    "蚕豆": "Broad beans",
    "香椿": "Toona sprouts",
    "荠菜": "Shepherd’s purse",
    "马兰头": "Indian aster",
    "韭菜": "Garlic chives",
    "蒜苗": "Garlic sprouts",
    "茼蒿": "Crown daisy",
    "西洋菜": "Watercress",
    "苋菜": "Amaranth greens",
    "茭白": "Water bamboo",
    "樱桃萝卜": "Cherry radish",
    "水萝卜": "Water radish",
    "白萝卜": "Daikon radish",
    "卷心菜": "Cabbage",
    "紫甘蓝": "Red cabbage",
    "花椰菜": "Cauliflower",
    "芹菜": "Celery",
    "樱桃": "Cherry",
    "枇杷": "Loquat",
    "桑葚": "Mulberry",
    "青梅": "Green plum",
    "菠萝": "Pineapple",
    "木瓜": "Papaya",
    "芒果": "Mango",
    "莲雾": "Wax apple",
    "春橙": "Spring orange",
    "沃柑": "Mandarin orange",
    "丑橘": "Dekopon",
    "金桔": "Kumquat",
    "柠檬": "Lemon",
    "青苹果": "Green apple",
    "梨": "Pear",
    "猕猴桃": "Kiwi",
    "蓝莓": "Blueberry",
    "甜豆": "Sugar snap peas",
    "豌豆苗": "Pea shoots",
    "豆苗": "Bean sprouts",
    "油麦菜": "A choy",
    "空心菜": "Water spinach",
    "丝瓜": "Luffa",
    "佛手瓜": "Chayote",
    "冬瓜": "Winter melon",
    "南瓜苗": "Pumpkin shoots",
    "山药": "Chinese yam",
    "莲藕": "Lotus root",
    "香菇": "Shiitake mushroom",
    "平菇": "Oyster mushroom",
    "金针菇": "Enoki mushroom",
    "口蘑": "Button mushroom",
    "木耳菜": "Malabar spinach",
    "苦菊": "Bitter lettuce",
    "娃娃菜": "Baby napa cabbage",
    "上海青": "Shanghai bok choy",
    "芥蓝": "Chinese broccoli",
    "彩椒": "Bell pepper",
    "西葫芦": "Zucchini",
    "西瓜": "Watermelon",
    "甜瓜": "Melon",
    "哈密瓜": "Hami melon",
    "香瓜": "Muskmelon",
    "苦瓜": "Bitter melon",
    "圣女果": "Cherry tomato",
    "茄子": "Eggplant",
    "毛豆": "Edamame",
    "四季豆": "Green beans",
    "豇豆": "Yardlong beans",
    "扁豆": "Hyacinth beans",
    "荸荠": "Water chestnut",
    "菱角": "Water caltrop",
    "红薯叶": "Sweet potato leaves",
    "南瓜藤": "Pumpkin vines",
    "桃子": "Peach",
    "油桃": "Nectarine",
    "蟠桃": "Flat peach",
    "李子": "Plum",
    "杏": "Apricot",
    "杏子": "Apricot",
    "杨梅": "Waxberry",
    "荔枝": "Lychee",
    "龙眼": "Longan",
    "火龙果": "Dragon fruit",
    "葡萄": "Grapes",
    "树莓": "Raspberry",
    "无花果": "Fig",
    "百香果": "Passion fruit",
    "椰子": "Coconut",
    "秋葵": "Okra",
    "芋头": "Taro",
    "竹荪": "Bamboo fungus",
    "银耳": "Snow fungus",
    "海带": "Kelp",
    "贝贝南瓜": "Mini pumpkin",
    "红薯": "Sweet potato",
    "紫薯": "Purple sweet potato",
    "青萝卜": "Green radish",
    "大白菜": "Napa cabbage",
    "雪梨": "Snow pear",
    "柿子": "Persimmon",
    "提子": "Table grapes",
    "石榴": "Pomegranate",
    "柚子": "Pomelo",
    "蜜柚": "Honey pomelo",
    "橘子": "Tangerine",
    "山楂": "Hawthorn",
    "枣": "Jujube",
    "冬枣": "Winter jujube",
    "杏鲍菇": "King oyster mushroom",
    "木耳": "Wood ear mushroom",
    "紫菜": "Nori",
    "大葱": "Scallion",
    "韭黄": "Yellow chives",
    "豆芽": "Bean sprouts",
    "黄豆芽": "Soybean sprouts",
    "绿豆芽": "Mung bean sprouts",
    "脐橙": "Navel orange",
    "血橙": "Blood orange",
    "砂糖橘": "Sugar mandarin",
    "甘蔗": "Sugarcane",
    "百合": "Lily bulb",
    "莲子": "Lotus seeds",
    "板栗": "Chestnut",
    "甜玉米": "Sweet corn",
  ]
}

struct PhoneSearch: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var phase
  @State private var drawer = false
  @State private var deleteLine: Talk?
  @State private var speaker = SpeechPlaybackService()
  @State private var player: AVAudioPlayer?
  @State private var wink = false
  private var chat: ChatStore { kitchen.chat }
  private var model: AppModel { kitchen.model }
  var body: some View {
    @Bindable var store = chat
    ZStack(alignment: .leading) {
      VStack(spacing: 0) {
        HStack {
          Button {
            drawer = true
          } label: {
            glyph("List").frame(width: 44, height: 44)
          }
          .accessibilityLabel(model.text("聊天记录", "Chats")).accessibilityIdentifier("chat-history")
          Spacer()
          Button {
            chat.select()
          } label: {
            glyph("NotePencil").frame(width: 44, height: 44)
          }
          .accessibilityLabel(model.text("新对话", "New chat")).accessibilityIdentifier("chat-new")
        }.overlay { Text("Chat").font(.title3.bold()) }.padding(.horizontal, 12)
        if chat.storageError {
          Text(model.text("未能保存本机记录", "Couldn’t save this chat")).foregroundStyle(.red)
        }
        if let context = chat.current.context {
          HStack {
            Text(context.displayTitle).font(.subheadline.bold()).lineLimit(2)
            Spacer()
            Button {
              chat.current.context = nil
              chat.current.contextServings = nil
              chat.persist()
            } label: {
              glyph("X", 18)
            }.accessibilityLabel(model.text("移除", "Remove"))
          }.padding(12).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16)).padding(
            .horizontal)
        }
        if chat.current.lines.isEmpty { welcome.transition(.opacity) } else { thread }
        ChatComposer(
          draft: $store.current.draft, busy: chat.busy,
          send: { text, photos, audio, foods in
            chat.send(text, photos, audio, foods, kitchen: kitchen)
          }, stop: chat.stop
        ).id(chat.current.id)
      }.foregroundStyle(Color.avocado)
        .allowsHitTesting(!drawer).accessibilityHidden(drawer)
      if drawer {
        Color.black.opacity(0.25).ignoresSafeArea().onTapGesture { drawer = false }.transition(
          .opacity)
        ChatDrawer(show: $drawer).transition(.move(edge: .leading))
      }
    }
    .animation(reduce ? nil : .snappy, value: drawer)
    .animation(reduce ? nil : .easeOut(duration: 0.22), value: chat.current.lines.isEmpty)
    .onChange(of: kitchen.tab) {
      if kitchen.tab != .search {
        chat.persist()
        speaker.stop()
        player?.stop()
        drawer = false
      }
    }
    .onChange(of: phase) { if phase != .active { chat.persist() } }
    .onDisappear {
      chat.persist()
      speaker.stop()
      player?.stop()
    }
    .alert(
      model.text("删除消息？", "Delete message?"),
      isPresented: Binding(get: { deleteLine != nil }, set: { if !$0 { deleteLine = nil } })
    ) {
      Button(model.text("删除", "Delete"), role: .destructive) {
        if let line = deleteLine { chat.remove(line: line.id) }
      }
      Button(model.text("取消", "Cancel"), role: .cancel) {}
    }
  }
  private func glyph(_ name: String, _ size: CGFloat = 24) -> some View {
    Image("Ph" + name + "Regular").resizable().scaledToFit().frame(width: size, height: size)
  }
  private var welcome: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Button {
          wink.toggle()
        } label: {
          Image("MurphyMascot").resizable().scaledToFit().frame(width: 104, height: 104)
            .rotationEffect(.degrees(wink && !reduce ? 9 : 0)).scaleEffect(
              wink && !reduce ? 1.1 : 1
            )
            .animation(.bouncy, value: wink)
        }.accessibilityLabel("Murphy")
        Text(
          chat.current.context == nil
            ? model.text("今天想做点什么？", "What’s cooking\ntoday?")
            : model.text("想问这道菜的什么？", "What would you\nlike to know?")
        )
        .font(.system(.largeTitle, design: .rounded, weight: .bold)).tracking(-1.4).fixedSize(
          horizontal: false, vertical: true
        ).padding(.top, 12).padding(.bottom, 26)
        if chat.current.context != nil {
          shortcut("BookBookmark", "Directions".phoneText, id: "chat-directions")
          shortcut("Users", model.text("改成四人份", "Make it for four"))
          shortcut("CookingPot", model.text("有什么食材可以替换？", "What can I substitute?"))
          shortcut("List", model.text("加入购物清单", "Add to my shopping list"))
        } else {
          shortcut("BowlFood", model.text("用现有食材做菜", "Use what I have"), draft: true)
          shortcut("CookingPot", model.text("推荐 15 分钟晚餐", "A 15-minute dinner"), id: "chat-dinner")
          shortcut("Sparkle", model.text("给我一个惊喜", "Surprise me"))
        }
      }.padding(.horizontal, 26).padding(.vertical, 26)
    }.scrollDismissesKeyboard(.interactively)
  }
  private func shortcut(_ icon: String, _ title: String, draft: Bool = false, id: String = "")
    -> some View
  {
    Button {
      if draft {
        chat.current.draft = model.text("我有", "I have ")
      } else {
        chat.send(title, [], nil, [], kitchen: kitchen)
      }
    } label: {
      HStack(spacing: 13) {
        Image("Ph" + icon + "Duotone").resizable().scaledToFit().frame(width: 22, height: 22)
          .padding(8)
          .foregroundStyle(Color.kitchenGreen).background(Color.lime.opacity(0.42), in: Circle())
        Text(title).font(.headline)
        Spacer()
        glyph("ArrowUpRight", 18)
      }.padding(.vertical, 12).contentShape(Rectangle())
    }.accessibilityIdentifier(id.isEmpty ? icon : id)
      .overlay(alignment: .bottom) { Divider() }
  }
  private var latestDirectionCount: Int {
    guard let last = chat.current.lines.last, last.directions == true,
      let id = last.cards.first?.id
    else { return 0 }
    return model.recipeDetails[id]?.steps.count ?? 0
  }

  private var thread: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 21) {
          ForEach(chat.current.lines) { line in
            bubble(line).transition(
              reduce ? .opacity : .move(edge: .bottom).combined(with: .opacity))
          }
          Color.clear.frame(height: 4).id("bottom")
        }.padding(.vertical, 16)
      }.scrollDismissesKeyboard(.interactively)
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        .onChange(of: chat.current.lines.last?.id) {
          withAnimation(reduce ? nil : .smooth) { proxy.scrollTo("bottom") }
        }
        .onChange(of: chat.current.lines.last?.cards.count) { proxy.scrollTo("bottom") }
        .onChange(of: latestDirectionCount) {
          if latestDirectionCount > 0 { proxy.scrollTo("bottom", anchor: .bottom) }
        }
        .onChange(of: chat.busy) { if !chat.busy { proxy.scrollTo("bottom") } }
        .id(chat.current.id)
    }
  }
  @ViewBuilder private func bubble(_ line: Talk) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 9) {
        if line.user {
          Spacer(minLength: 32)
        } else {
          ReplyAvatar(active: chat.active(line.id))
        }
        VStack(alignment: .leading, spacing: 6) {
          if !line.photos.isEmpty {
            HStack(spacing: 4) {
              ForEach(line.photos, id: \.self) { key in
                AsyncImage(url: chat.file(key)) { image in
                  image.resizable().scaledToFill()
                } placeholder: {
                  ProgressView()
                }
                .frame(width: 48, height: 54).clipShape(RoundedRectangle(cornerRadius: 9))
              }
            }
          }
          if let voice = line.audio {
            Button {
              player?.stop()
              player = try? AVAudioPlayer(contentsOf: chat.file(voice))
              player?.play()
            } label: {
              Label(model.text("播放语音", "Play voice"), systemImage: "waveform")
            }
          }
          if let progress = chat.active(line.id) ? chat.progress : line.progress {
            ReplyActivity(progress: progress) {
              chat.continueOffline(line.id, kitchen: kitchen)
            }
          }
          if !line.text.isEmpty {
            Text(line.text).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
          }
        }.padding(line.user ? 14 : 4)
          .background(
            line.user ? Color.avocado.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 20)
          )
        if !line.user { Spacer(minLength: 3) }
      }.padding(.horizontal, 16)
        .contextMenu {
          Button(model.text("复制", "Copy"), systemImage: "doc.on.doc") {
            UIPasteboard.general.string = line.text
          }
          if line.user {
            Button(model.text("编辑为新对话", "Edit in new chat"), systemImage: "pencil") {
              chat.branch(line, retry: false, kitchen: kitchen)
            }
          }
          Button(model.text("删除", "Delete"), systemImage: "trash", role: .destructive) {
            deleteLine = line
          }
        }
      if line.directions == true, let recipe = line.cards.first, kitchen.prefs.allows(recipe) {
        ChatDirections(recipe: recipe, servings: line.servings).padding(.horizontal, 16)
      } else if !line.cards.isEmpty {
        ScrollView(.horizontal) {
          LazyHStack(alignment: .top, spacing: 12) {
            ForEach(line.cards.filter { kitchen.prefs.allows($0) }) { recipe in
              ChatDish(recipe: recipe, servings: line.servings).containerRelativeFrame(.horizontal)
              { width, _ in
                min(width * 0.76, 330)
              }
            }
          }.scrollTargetLayout()
        }.scrollTargetBehavior(.viewAligned).contentMargins(.horizontal, 16).scrollIndicators(
          .hidden)
      }
      if let proposal = line.proposal { confirm(proposal, line.id) }
      if line.failed {
        Text((line.failure ?? .interrupted).message(model))
          .accessibilityIdentifier("chat-error")
          .font(.footnote).foregroundStyle(.secondary).padding(.horizontal)
        HStack {
          Button(model.text("重试", "Try again")) { chat.branch(line, retry: true, kitchen: kitchen) }
          Button(
            chat.current.recipes.count == 1
              ? model.text("离线继续", "Continue offline") : model.text("离线查找", "Browse offline")
          ) {
            chat.branch(line, retry: true, kitchen: kitchen, offline: true)
          }
        }.buttonStyle(.bordered).padding(.horizontal).disabled(chat.busy)
      } else if !line.user && !chat.busy {
        HStack(spacing: 19) {
          Button(model.text("朗读", "Read aloud"), systemImage: "speaker.wave.2") {
            speaker.speak(line.text, locale: kitchen.voiceLocale)
          }
          Button(model.text("复制", "Copy"), systemImage: "doc.on.doc") {
            UIPasteboard.general.string = line.text
          }
          Button(model.text("重新生成", "Regenerate"), systemImage: "arrow.clockwise") {
            chat.branch(line, retry: true, kitchen: kitchen)
          }
          ForEach([true, false], id: \.self) { liked in
            Button(
              liked ? model.text("喜欢", "Helpful") : model.text("不喜欢", "Unhelpful"),
              systemImage: (liked ? "hand.thumbsup" : "hand.thumbsdown")
                + (line.rating == liked ? ".fill" : "")
            ) {
              if let i = chat.current.lines.firstIndex(where: { $0.id == line.id }) {
                chat.current.lines[i].rating = line.rating == liked ? nil : liked
                chat.persist()
              }
            }
          }
        }.labelStyle(.iconOnly).font(.subheadline).foregroundStyle(.secondary).frame(height: 36)
          .padding(.horizontal, 20)
      }
    }
  }
  private func confirm(_ action: KitchenAction, _ id: UUID) -> some View {
    let names = [
      "remember": model.text("记住", "Remember"), "save": model.text("收藏", "Save"),
      "cook": model.text("开始做菜", "Cook"), "shopping": model.text("加入购物清单", "Add to shopping"),
    ]
    let target = action.value ?? action.recipe?.displayTitle ?? ""
    var title = (names[action.action] ?? "") + " · " + target
    if action.action == "shopping", let count = action.servings {
      title += model.text(" · \(count) 人份", count == 1 ? " · 1 serving" : " · \(count) servings")
    }
    return HStack {
      Button(title) {
        if let recipe = action.recipe, kitchen.prefs.allows(recipe) {
          switch action.action {
          case "shopping":
            var snapshot = recipe
            if let detail = model.recipeDetails[recipe.id], !detail.ingredients.isEmpty {
              snapshot.ingredients = detail.ingredients
              snapshot.extraIngredients = detail.extraIngredients ?? recipe.extraIngredients
            }
            kitchen.shopping.add(snapshot, servings: action.servings)
          case "save": if !model.isFavorite(recipe.id) { Task { await kitchen.toggle(recipe) } }
          default:
            chat.cookOnOpen = recipe.id
            kitchen.open(recipe, servings: action.servings)
          }
        } else if let value = action.value {
          chat.memory = Array(([value] + chat.memory.filter { $0 != value }).prefix(20))
        }
        dismissAction(id)
      }.buttonStyle(.borderedProminent).tint(.kitchenGreen).foregroundStyle(.white)
        .fixedSize(horizontal: false, vertical: true)
      Button(model.text("取消", "Cancel")) { dismissAction(id) }.fixedSize()
    }.padding(.horizontal)
  }
  private func dismissAction(_ id: UUID) {
    if let i = chat.current.lines.firstIndex(where: { $0.id == id }) {
      chat.current.lines[i].proposal = nil
      chat.persist()
    }
  }
}

private struct ChatDirections: View {
  @Environment(PhoneKitchen.self) private var kitchen
  let recipe: RecipeSummary
  let servings: Int?

  var body: some View {
    let steps = recipe.bundledDish?.steps ?? kitchen.model.recipeDetails[recipe.id]?.steps ?? []
    VStack(spacing: 12) {
      if !steps.isEmpty {
        StepStory(recipe: recipe, steps: steps)
      } else if kitchen.model.recipeDetailStates[recipe.id] == .streaming {
        DirectionsActivity(recipeID: recipe.id)
      } else {
        Text("Directions unavailable")
        if kitchen.online {
          Button("Try again") { kitchen.detail(recipe, retry: true) }
        }
      }
      HStack {
        Button {
          kitchen.open(recipe, servings: servings)
        } label: {
          Label(kitchen.model.text("查看菜谱", "View recipe"), systemImage: "book.closed")
        }.accessibilityIdentifier("open-" + recipe.id)
        Spacer()
        if !steps.isEmpty {
          Button {
            kitchen.chat.cookOnOpen = recipe.id
            kitchen.open(recipe, servings: servings)
          } label: {
            Label(
              (kitchen.progress?.recipe.id == recipe.id ? "Continue cooking" : "Start cooking")
                .phoneText,
              systemImage: "play.fill"
            )
            .padding(.horizontal, 16).frame(minHeight: 46)
            .foregroundStyle(.white).background(Color.kitchenGreen, in: Capsule())
          }.accessibilityIdentifier("chat-start")
        }
      }.buttonStyle(.plain).font(.subheadline.bold())
    }
  }
}

private struct ChatDish: View {
  @Environment(PhoneKitchen.self) var kitchen
  let recipe: RecipeSummary
  let servings: Int?
  var body: some View {
    VStack(spacing: 4) {
      Button {
        kitchen.open(recipe, servings: servings)
      } label: {
        VStack(alignment: .leading, spacing: 8) {
          FoodPhoto(recipe: recipe, aspect: 1.6).clipShape(RoundedRectangle(cornerRadius: 20))
          Text(recipe.displayTitle).font(.title3.bold()).tracking(-0.6).lineLimit(
            2, reservesSpace: true)
          if let why = recipe.fitReasons?.first {
            Text(why).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
          }
          HStack(spacing: 9) {
            Label("\(recipe.estimatedTimeMinutes ?? 0) min", systemImage: "clock")
            let count = servings ?? recipe.baseServings
            Label(
              kitchen.model.text("\(count) 人份", count == 1 ? "1 serving" : "\(count) servings"),
              systemImage: "person.2")
            Text((recipe.difficulty ?? "easy").capitalized.phoneText)
            Spacer()
            Image("PhArrowRightRegular").resizable().frame(width: 19, height: 19)
          }.font(.caption.bold())
        }.padding(10).background(Color.kitchenCanvas, in: RoundedRectangle(cornerRadius: 26))
          .overlay { RoundedRectangle(cornerRadius: 26).stroke(.secondary.opacity(0.18)) }
      }.buttonStyle(.plain).accessibilityIdentifier("open-" + recipe.id)
        .overlay(alignment: .topTrailing) { SaveDish(recipe: recipe).padding(12) }
      Button {
        kitchen.chat.showDirections(recipe, servings: servings, kitchen: kitchen)
      } label: {
        Label("Directions", systemImage: "book.closed").font(.subheadline.bold())
          .frame(maxWidth: .infinity, minHeight: 44).background(
            Color.avocado.opacity(0.07), in: Capsule())
      }.buttonStyle(.plain).disabled(kitchen.chat.busy).accessibilityIdentifier(
        "directions-" + recipe.id)
    }
  }
}

private struct ChatDrawer: View {
  @Environment(PhoneKitchen.self) var kitchen
  @Binding var show: Bool
  @State private var renaming: Discussion?
  @State private var deleting: Discussion?
  @State private var title = ""
  @State private var editIndex: Int?
  @State private var memory = ""
  private var chat: ChatStore { kitchen.chat }
  private var model: AppModel { kitchen.model }
  var body: some View {
    VStack {
      HStack {
        Text(model.text("聊天记录", "Chats")).font(.title.bold())
        Spacer()
        Button(model.text("完成", "Done")) { show = false }
      }.padding()
      List {
        ForEach(([chat.current] + chat.history).sorted { $0.pinned && !$1.pinned }) { item in
          Button {
            if item.id != chat.current.id { chat.select(item) }
            show = false
          } label: {
            Label(
              item.title.isEmpty ? model.text("新对话", "New chat") : item.title,
              systemImage: item.pinned ? "pin.fill" : "bubble.left"
            )
            .lineLimit(2)
          }.accessibilityIdentifier("chat-thread-" + item.id.uuidString).contextMenu {
            Button(item.pinned ? model.text("取消置顶", "Unpin") : model.text("置顶", "Pin")) {
              var copy = item
              copy.pinned.toggle()
              chat.update(copy)
            }
            Button(model.text("重命名", "Rename")) {
              title = item.title
              renaming = item
            }
            Button(model.text("删除", "Delete"), role: .destructive) { deleting = item }
          }.swipeActions {
            Button(model.text("删除", "Delete"), role: .destructive) { deleting = item }
          }
        }
        Section {
          ForEach(chat.memory.indices, id: \.self) { i in
            Button(chat.memory[i]) {
              memory = chat.memory[i]
              editIndex = i
            }
          }.onDelete { chat.memory.remove(atOffsets: $0) }
          Button(model.text("添加偏好", "Add a preference"), systemImage: "plus") {
            memory = ""
            editIndex = chat.memory.count
          }.disabled(chat.memory.count >= 20)
          if !chat.memory.isEmpty {
            Button(model.text("清空记忆", "Clear memory"), role: .destructive) { chat.memory = [] }
          }
        } header: {
          Text(model.text("本机记忆", "Memory"))
        } footer: {
          Text(
            model.text(
              "联网对话会带上这些偏好。过敏原请在厨房设置中选择。",
              "Sent with online chats. Set food exclusions separately in My kitchen."))
        }
      }.listStyle(.plain)
    }.frame(maxWidth: 320).background(Color.kitchenCanvas)
      .alert(
        model.text("删除对话和附件？", "Delete chat and attachments?"),
        isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })
      ) {
        Button(model.text("删除", "Delete"), role: .destructive) {
          if let item = deleting { chat.remove(thread: item.id) }
        }
        Button(model.text("取消", "Cancel"), role: .cancel) {}
      }
      .alert(
        model.text("重命名", "Rename"),
        isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })
      ) {
        TextField(model.text("标题", "Title"), text: $title)
        Button(model.text("保存", "Save")) {
          if var item = renaming {
            item.title = String(title.prefix(80))
            chat.update(item)
          }
        }
        Button(model.text("取消", "Cancel"), role: .cancel) {}
      }
      .alert(
        model.text("饮食偏好", "Food preference"),
        isPresented: Binding(get: { editIndex != nil }, set: { if !$0 { editIndex = nil } })
      ) {
        TextField(model.text("偏好", "Preference"), text: $memory)
        Button(model.text("保存", "Save")) {
          let note = String(memory.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160))
          if let i = editIndex, !note.isEmpty {
            if chat.memory.indices.contains(i) {
              chat.memory[i] = note
            } else {
              chat.memory.append(note)
            }
          }
        }
        Button(model.text("取消", "Cancel"), role: .cancel) {}
      }
  }
}
