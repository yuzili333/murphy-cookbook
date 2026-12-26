import MurphyCore
import SwiftUI

struct CookingProgress: Codable {
  let recipe: RecipeSummary
  let steps: [CookingStep]
  var index: Int
  var deadline: Date?
}

struct PhoneRecipe: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var checked = Set<String>()
  @State private var cooking = false
  @State private var replace = false
  @State private var chosenServings: Int?
  @State private var added = false
  @Environment(\.dynamicTypeSize) private var typeSize
  let recipe: RecipeSummary

  private var model: AppModel { kitchen.model }
  private var progress: CookingProgress? {
    guard let saved = kitchen.progress, saved.recipe.id == recipe.id,
      saved.steps.indices.contains(saved.index)
    else { return nil }
    return saved
  }
  private var detail: RecipeDetail? { model.recipeDetails[recipe.id] }
  private var steps: [CookingStep] {
    progress?.steps ?? recipe.bundledDish?.steps ?? detail?.steps ?? []
  }

  private var servings: Int { chosenServings ?? kitchen.openedServings ?? recipe.baseServings }
  private var ingredients: [RecipeIngredient] {
    if let detail, !detail.ingredients.isEmpty { return detail.ingredients }
    return recipe.ingredients ?? []
  }

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          HStack(spacing: 14) {
            FoodPhoto(recipe: recipe).frame(width: 72).clipShape(.rect(cornerRadius: 18))
            VStack(alignment: .leading, spacing: 4) {
              Text(recipe.displayTitle).font(.title2.bold()).tracking(-0.6)
                .foregroundStyle(Color.avocado).accessibilityAddTraits(.isHeader)
              RecipeFacts(recipe: recipe, compact: true)
            }
          }
          if !steps.isEmpty {
            HStack {
              Text("Directions").font(.title2.bold())
              Spacer()
              if !ingredients.isEmpty {
                Button {
                  withAnimation(reduce ? nil : .smooth) {
                    proxy.scrollTo("ingredients", anchor: .top)
                  }
                } label: {
                  HStack(spacing: 4) {
                    Text(model.text("查看食材", "Ingredients"))
                    Image(systemName: "chevron.down").font(.caption)
                  }.font(.subheadline.bold()).frame(minHeight: 44)
                }
              }
            }
            StepStory(recipe: recipe, steps: steps, showChapters: true)
            if let fact = recipe.bundledDish?.fact {
              Label("Fun fact", systemImage: "lightbulb.fill").font(.title3.bold()).foregroundStyle(
                Color.avocado)
              Text(fact.phoneText)
            }
          } else if model.recipeDetailStates[recipe.id] == .streaming {
            DirectionsActivity(recipeID: recipe.id)
          } else {
            ContentUnavailableView("Directions unavailable", systemImage: "wifi.exclamationmark")
            Button("Try again") { kitchen.detail(recipe, retry: true) }
          }
          Divider().id("ingredients")
          servingControls
          recipeActions
          if !ingredients.isEmpty { checklist }
          preparation
          if model.hasConfiguredVideo(for: recipe) {
            Button("Watch video", systemImage: "play.circle") {
              Task { await model.loadVideo(for: recipe) }
            }
          }
        }.padding(.horizontal, 20).padding(.bottom, 24)
      }
    }
    .background(Color.kitchenCanvas)
    .navigationTitle(model.text("菜谱详情", "Recipe"))
    .toolbar(.visible, for: .navigationBar)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) { SaveDish(recipe: recipe) }
    }
    .safeAreaInset(edge: .bottom) {
      if !steps.isEmpty {
        Button {
          if kitchen.progress != nil && progress == nil { replace = true } else { start() }
        } label: {
          Text((progress == nil ? "Start cooking" : "Continue cooking").phoneText)
            .font(.headline).frame(maxWidth: .infinity, minHeight: 28)
        }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
          .tint(.kitchenGreen).foregroundStyle(.white).padding().background(.regularMaterial)
      }
    }
    .confirmationDialog(
      "Replace your current cooking progress?", isPresented: $replace, titleVisibility: .visible
    ) {
      Button("Start this recipe", role: .destructive) { start() }
    }
    .accessibilityHidden(cooking)
    .fullScreenCover(isPresented: $cooking) {
      CookingGuide().environment(kitchen)
    }
    .onChange(of: steps.isEmpty, initial: true) {
      if !steps.isEmpty && kitchen.chat.cookOnOpen == recipe.id {
        kitchen.chat.cookOnOpen = nil
        if kitchen.progress != nil && progress == nil { replace = true } else { start() }
      }
    }
    .onChange(of: servings) { added = false }
    .sensoryFeedback(.success, trigger: added) { _, current in current }
    .task(id: recipe.id) {
      if recipe.bundledDish == nil && detail == nil { kitchen.detail(recipe) }
    }
    .onDisappear {
      if kitchen.chat.cookOnOpen == recipe.id { kitchen.chat.cookOnOpen = nil }
      if !cooking && model.recipeDetailStates[recipe.id] == .streaming {
        model.cancelDetailGeneration(recipeID: recipe.id)
      }
    }
  }

  private var servingControls: some View {
    let layout =
      typeSize >= .xxxLarge
      ? AnyLayout(VStackLayout(alignment: .leading))
      : AnyLayout(HStackLayout())
    return layout {
      Text("You’ll need").font(.title2.bold())
      if typeSize < .xxxLarge { Spacer(minLength: 0) }
      HStack(spacing: 0) {
        Button {
          chosenServings = servings - 1
        } label: {
          Image(systemName: "minus").frame(width: 44, height: 44)
        }.disabled(servings <= 1)
          .accessibilityLabel(model.text("减少份数", "Fewer servings"))
          .accessibilityIdentifier("servings-decrease")
        Text(model.text("\(servings) 人份", servings == 1 ? "1 serving" : "\(servings) servings"))
          .font(.subheadline.bold()).monospacedDigit().accessibilityIdentifier("recipe-servings")
        Button {
          chosenServings = servings + 1
        } label: {
          Image(systemName: "plus").frame(width: 44, height: 44)
        }.disabled(servings >= max(12, recipe.baseServings))
          .accessibilityLabel(model.text("增加份数", "More servings"))
          .accessibilityIdentifier("servings-increase")
      }.foregroundStyle(Color.avocado).background(Color.avocado.opacity(0.08), in: Capsule())
    }
  }

  private var recipeActions: some View {
    let layout =
      typeSize >= .xxLarge ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: 10))
    return layout {
      Button {
        var snapshot = recipe
        snapshot.ingredients = ingredients
        snapshot.extraIngredients = detail?.extraIngredients ?? recipe.extraIngredients
        kitchen.shopping.add(snapshot, servings: servings)
        added = true
      } label: {
        HStack(spacing: 6) {
          Image(added ? "PhCheckRegular" : "PhListDuotone").resizable().frame(width: 21, height: 21)
          Text(
            added ? model.text("已加入清单", "Added to list") : model.text("加入购物清单", "Add to shopping"))
        }.frame(maxWidth: .infinity, minHeight: 48)
          .foregroundStyle(Color.kitchenGreen)
          .background(Color.lime, in: Capsule())
      }.disabled(ingredients.isEmpty || added).accessibilityIdentifier("add-to-shopping")
      Button {
        kitchen.chat.ask(recipe: recipe, kitchen: kitchen, servings: servings)
      } label: {
        HStack(spacing: 6) {
          Image("PhChatCircleDotsDuotone").resizable().frame(width: 21, height: 21)
          Text("Ask Murphy")
        }.frame(maxWidth: .infinity, minHeight: 48)
          .foregroundStyle(Color.avocado)
          .overlay(Capsule().stroke(Color.avocado.opacity(0.35)))
      }.accessibilityIdentifier("ask-recipe")
    }.buttonStyle(.plain).font(.subheadline.bold())
  }

  private var preparation: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Before you start").font(.title2.bold())
      Label(
        "Wash your hands. Check ingredients and labels with a grown-up.",
        systemImage: "hand.raised.fill"
      )
      .foregroundStyle(Color.avocado)
      if let dish = recipe.bundledDish {
        if !dish.contains.isEmpty {
          Text(
            "Check for ".phoneText
              + dish.contains.map { $0.rawValue.phoneText }.sorted().joined(separator: ", ")
          )
          .font(.subheadline.bold())
        }
        Text("Kitchen tools").font(.headline).padding(.top, 4)
        Text(dish.tools.phoneText)
      } else {
        Text("This recipe’s ingredients haven’t been verified. Review every step together.")
        if let extras = detail?.extraIngredients ?? recipe.extraIngredients, !extras.isEmpty {
          Text(model.text("还需要 · ", "Also needed · ") + extras.joined(separator: ", "))
        }
      }
      if let notes = detail?.riskAlerts ?? recipe.riskAlerts {
        ForEach(notes, id: \.self) { Label($0, systemImage: "exclamationmark.triangle") }
      }
    }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.avocado.opacity(0.055), in: .rect(cornerRadius: 18))
  }

  private var checklist: some View {
    let scale = Double(servings) / Double(recipe.baseServings)
    return VStack(alignment: .leading, spacing: 6) {
      ForEach(ingredients) { ingredient in
        let selected = checked.contains(ingredient.id)
        Button {
          if !checked.insert(ingredient.id).inserted { checked.remove(ingredient.id) }
        } label: {
          HStack(alignment: .firstTextBaseline) {
            Image(systemName: selected ? "checkmark.circle.fill" : "circle").foregroundStyle(
              Color.avocado)
            Text(Ingredient(name: ingredient.name).phoneName).strikethrough(selected)
            Spacer()
            Text(IngredientAmount.display(ingredient.quantity, scale: scale)).foregroundStyle(
              .secondary)
          }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        Divider()
      }
      if scale != 1 {
        Text(
          model.text(
            "只换算了可识别的用量。请与大人一起核对其他用量和烹饪步骤。",
            "Only numeric amounts change. Check other quantities and the original steps with a grown-up."
          )
        )
        .font(.footnote).foregroundStyle(.secondary)
      }
    }
  }

  private func start() {
    if progress == nil {
      kitchen.saveProgress(CookingProgress(recipe: recipe, steps: steps, index: 0))
    }
    cooking = true
  }
}

extension CookingStep {
  var needsAdult: Bool {
    if requiresParentAssist || parentAction?.nonEmpty != nil
      || !["low", "none"].contains(riskLevel.lowercased())
    {
      return true
    }
    let text = [title, description, childAction ?? "", tip].joined(separator: " ").lowercased()
    return [
      "knife", "cut ", "chop", "slice ", "stove", "blender", "oven", "heat ", "boil", "hot ", "fry",
      "bake", "microwave", "grill", "simmer", "grate ", "toaster", "appliance", "sharp", "pan ",
      "steam ", "flame",
    ].contains { text.contains($0) }
  }

  // Older saved AI steps used a generic handoff as the description.
  var instruction: String? {
    guard let text = description.nonEmpty else { return nil }
    if needsAdult, parentAction?.nonEmpty != nil,
      [
        "Grown-up task", "大人操作", "Stand back and let a grown-up do this step.", "请退后，让大人完成这一步。",
        parentAction,
      ].contains(text)
    {
      return nil
    }
    return text.phoneText
  }

  var adultLine: String? {
    guard needsAdult else { return nil }
    let action = parentAction?.nonEmpty?.phoneText ?? instruction ?? adultInstruction
    return (String.phoneChinese ? "大人操作 · " : "Grown-up · ") + action
  }

  var sharedInstruction: String? {
    if needsAdult && parentAction?.nonEmpty == nil { return nil }
    return instruction
  }

  var spoken: String {
    let child = childAction == description ? nil : childAction?.nonEmpty?.phoneText
    return [title.phoneText, adultLine, sharedInstruction, child, tip.nonEmpty?.phoneText]
      .compactMap { $0 }.joined(separator: ". ")
  }
}

struct StepActions: View {
  let step: CookingStep
  var compact = false
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      if let text = step.sharedInstruction {
        Text(text).font(compact ? .body : .title3).lineSpacing(3)
      }
      if let adult = step.adultLine {
        Label(adult, systemImage: "hand.raised.fill")
          .font(compact ? .subheadline.weight(.semibold) : .body.weight(.semibold))
          .lineSpacing(3).foregroundStyle(Color(red: 1, green: 0.83, blue: 0.55))
          .padding(.vertical, 9).padding(.horizontal, 12)
          .background(.black.opacity(0.45), in: .rect(cornerRadius: 14))
          .accessibilityIdentifier("adult-instruction")
      }
    }.fixedSize(horizontal: false, vertical: true)
  }
}

private struct CookingGuide: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var speaker = SpeechPlaybackService()
  @State private var completed: RecipeSummary?
  @State private var asking = false
  @State private var answer: String?
  @State private var wasAwake = false
  @Environment(\.scenePhase) private var phase

  var body: some View {
    Group {
      if let completed {
        RecipeFinish(recipe: completed)
      } else if let progress = kitchen.progress {
        let step = progress.steps[progress.index]
        ZStack(alignment: .bottom) {
          StepBackdrop(recipe: progress.recipe, index: progress.index).ignoresSafeArea()
          guide(progress, step: step)
        }
        .buttonStyle(.plain).foregroundStyle(.white)
        .animation(reduce ? nil : .smooth(duration: 0.35), value: progress.index)
        .sensoryFeedback(.selection, trigger: progress.index)
        .onChange(of: progress.index, initial: true) {
          speaker.stop()
          if kitchen.prefs.autoRead && phase == .active {
            speaker.speak(step.spoken, locale: kitchen.voiceLocale)
          }
        }
        .sheet(isPresented: $asking) {
          StepQuestions(recipe: progress.recipe, step: step).environment(kitchen)
        }
      }
    }
    .onAppear {
      wasAwake = UIApplication.shared.isIdleTimerDisabled
      UIApplication.shared.isIdleTimerDisabled = true
    }
    .onChange(of: phase) {
      if phase == .background {
        speaker.stop()
        asking = false
      }
    }
    .onDisappear {
      speaker.stop()
      UIApplication.shared.isIdleTimerDisabled = wasAwake
    }
  }

  private func guide(_ progress: CookingProgress, step: CookingStep) -> some View {
    let last = progress.index == progress.steps.count - 1
    return VStack(spacing: 14) {
      HStack {
        Button {
          dismiss()
        } label: {
          Image(systemName: "pause.fill").storyCircle()
        }.accessibilityLabel("Pause".phoneText)
        Spacer()
        Text(progress.recipe.displayTitle).font(.headline).multilineTextAlignment(.center)
          .lineLimit(2)
        Spacer()
        Button {
          speaker.speak(step.spoken, locale: kitchen.voiceLocale)
        } label: {
          Image(systemName: "speaker.wave.2").storyCircle()
        }.accessibilityLabel("Read step aloud")
      }
      StoryProgress(index: progress.index, count: progress.steps.count)
      ScrollView {
        instructions(progress, step: step)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.vertical, 10)
      }
      .defaultScrollAnchor(.bottom, for: .alignment)
      .scrollIndicators(.hidden)
      .id(progress.index).transition(.opacity)
      HStack(spacing: 14) {
        Button {
          change(-1, from: progress)
        } label: {
          Image(systemName: "arrow.left").storyCircle()
        }.accessibilityLabel("Back").disabled(progress.index == 0)
          .opacity(progress.index == 0 ? 0.45 : 1)
        Button {
          guard kitchen.progress?.index == progress.index else { return }
          if last {
            speaker.stop()
            kitchen.prefs.finish(progress.recipe)
            completed = progress.recipe
            kitchen.saveProgress(nil)
            UIApplication.shared.isIdleTimerDisabled = wasAwake
          } else {
            change(1, from: progress)
          }
        } label: {
          HStack(spacing: 14) {
            Text((last ? "Finish" : "Next step").phoneText)
            Image(systemName: last ? "checkmark" : "arrow.right")
          }.frame(maxWidth: .infinity, minHeight: 58)
        }.storyPrimary()
      }
    }.padding(.horizontal, 22).padding(.bottom, 12)
      .contentShape(Rectangle()).stepSwipe { change($0, from: progress) }
  }

  private func change(_ offset: Int, from progress: CookingProgress) {
    guard kitchen.progress?.index == progress.index,
      progress.steps.indices.contains(progress.index + offset)
    else { return }
    answer = nil
    kitchen.moveStep(by: offset)
  }

  private func instructions(_ progress: CookingProgress, step: CookingStep) -> some View {
    VStack(alignment: .leading, spacing: 13) {
      if progress.recipe.bundledDish == nil {
        StepIllustration(step: step).frame(height: 158).padding(.bottom, 30)
      }
      Text("Step \(progress.index + 1) of \(progress.steps.count)")
        .font(.subheadline.bold()).tracking(1.2).foregroundStyle(Color.lime)
      Text(step.title.phoneText).font(.largeTitle.bold()).tracking(-0.8)
      StepActions(step: step)
      if let child = step.childAction?.nonEmpty, child != step.description {
        Text(child.phoneText).font(.headline)
      }
      if let seconds = progress.recipe.bundledDish?.timers[progress.index] {
        StepTimer(progress: progress, seconds: seconds)
      }
      HStack {
        if step.tip.nonEmpty != nil || step.explanation != step.description
          || step.expectedResult?.nonEmpty != nil
        {
          Button {
            answer =
              answer == nil
              ? step.tip.nonEmpty ?? step.expectedResult?.nonEmpty ?? step.explanation : nil
          } label: {
            Label(kitchen.model.text("小贴士", "Tips"), systemImage: "lightbulb")
          }.guideTool()
        }
        Spacer()
        if kitchen.online {
          Button {
            speaker.stop()
            asking = true
          } label: {
            Label("Ask Murphy", systemImage: "bubble.left.and.text.bubble.right")
          }.guideTool()
        } else {
          Menu {
            Button("What does this mean?") { answer = step.explanation }
            Button("Can I use something else?") {
              answer =
                "Check with a grown-up before swapping anything. Read the label together. If you’re unsure, pause and choose another recipe."
            }
            Button("How do I know it’s ready?") {
              answer =
                step.expectedResult?.nonEmpty ?? step.parentAction?.nonEmpty
                ?? "Check your work against the step with a grown-up before moving on."
            }
            Button("Show me again") { speaker.speak(step.spoken, locale: kitchen.voiceLocale) }
          } label: {
            Label("Offline tips", systemImage: "questionmark.bubble")
          }.guideTool()
        }
      }.padding(.top, 8)
      if let answer {
        Text(answer.phoneText).padding().background(
          .white.opacity(0.14), in: .rect(cornerRadius: 14))
      }
    }.shadow(color: .black.opacity(0.6), radius: 3, y: 1)
  }
}

extension View {
  fileprivate func guideTool() -> some View {
    font(.subheadline.bold()).padding(.horizontal, 14).frame(minHeight: 46)
      .background(.white.opacity(0.16), in: Capsule())
  }
}

extension CookingStep {
  fileprivate var explanation: String {
    let glossary = [
      ("simmer", "Simmer means cook gently with tiny bubbles. Let a grown-up handle the heat."),
      ("rinse", "Rinse means wash under clean running water."),
      ("slice", "Slice means cut into thin pieces. Let a grown-up use the knife."),
      ("fold", "Fold means gently lift one side over the other."),
      ("toss", "Toss means mix gently until the pieces are coated."),
      ("whisk", "Whisk means stir quickly to mix everything evenly."),
      ("dice", "Dice means cut into small cubes. Ask a grown-up to do it."),
      ("mash", "Mash means press with a fork until soft."),
    ]
    return glossary.first { (title + " " + description).lowercased().contains($0.0) }?.1 ?? tip
      .nonEmpty ?? childAction?
      .nonEmpty ?? description
  }
}

private struct StepTimer: View {
  @Environment(PhoneKitchen.self) private var kitchen
  let progress: CookingProgress
  let seconds: Int
  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { context in
      let remaining = progress.deadline.map {
        max(0, Int(ceil($0.timeIntervalSince(context.date))))
      }
      Button {
        var copy = progress
        copy.deadline =
          remaining == nil || remaining == 0 ? Date.now.addingTimeInterval(Double(seconds)) : nil
        kitchen.saveProgress(copy)
      } label: {
        Label(timerText(remaining), systemImage: "timer").monospacedDigit().font(.headline)
      }.buttonStyle(.bordered).tint(.white).sensoryFeedback(.success, trigger: remaining == 0)
    }
  }
  private func timerText(_ remaining: Int?) -> String {
    if let remaining {
      return remaining == 0
        ? "Time’s up · Restart".phoneText
        : String(format: "%02d:%02d · Cancel".phoneText, remaining / 60, remaining % 60)
    }
    return kitchen.model.text("开始 \(seconds / 60) 分钟计时", "Start \(seconds / 60) min timer")
  }
}

private struct RecipeFinish: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var appeared = false
  @State private var rating: Bool?
  @State private var response = ""
  @State private var failed = false
  @State private var attempt = 0
  let recipe: RecipeSummary
  @State private var mood: Int?

  private func feedback(_ index: Int, _ name: String, _ symbol: String) -> some View {
    Button {
      mood = index
      // A neutral reaction clears the local preference. The API accepts only likes/dislikes.
      rating = index == 1 ? nil : index == 2
      kitchen.prefs.ratings[recipe.id] = rating
      attempt += 1
    } label: {
      VStack(spacing: 9) {
        Image(systemName: symbol).font(.title)
        Text(name).font(.footnote.bold())
      }.frame(maxWidth: .infinity, minHeight: 86)
        .foregroundStyle(mood == index ? Color.kitchenGreen : .white)
        .background(mood == index ? Color.lime : .white.opacity(0.13), in: .rect(cornerRadius: 20))
    }.buttonStyle(.plain).accessibilityLabel(name)
      .accessibilityAddTraits(mood == index ? .isSelected : [])
  }

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(spacing: 16) {
          HStack {
            Button {
              dismiss()
            } label: {
              Image(systemName: "xmark").storyCircle()
            }
            .accessibilityLabel(kitchen.model.text("关闭", "Close"))
            Spacer()
            Text("You did it!").font(.headline)
            Spacer()
            Button {
              dismiss()
            } label: {
              Image(systemName: "checkmark").storyCircle()
            }.accessibilityLabel(kitchen.model.text("确认", "Confirm"))
          }
          FoodPhoto(recipe: recipe).clipShape(Circle()).frame(maxWidth: 282)
            .overlay {
              GeometryReader { proxy in
                ForEach(0..<8, id: \.self) { i in
                  let angle = Double(i) * Double.pi / 4 + 0.29
                  Image(systemName: "sparkle").font(i % 2 == 0 ? .title : .title3)
                    .foregroundStyle(Color(red: 1, green: 0.50, blue: 0.30))
                    .position(
                      x: proxy.size.width * (0.5 + cos(angle) * 0.54),
                      y: proxy.size.height * (0.5 + sin(angle) * 0.54)
                    )
                    .scaleEffect(appeared || reduce ? 1 : 0.01)
                    .animation(
                      reduce ? nil : .spring(duration: 0.56, bounce: 0.40).delay(Double(i) * 0.045),
                      value: appeared)
                }
              }.accessibilityHidden(true)
            }.padding(.vertical, 22).padding(.horizontal, 22)
          Text(recipe.displayTitle).font(.title.bold()).multilineTextAlignment(.center)
          Label(
            (kitchen.prefs.total == 1 ? "New award · My first recipe" : "Added to Cooked")
              .phoneText,
            systemImage: "star.fill"
          ).foregroundStyle(Color.lime).font(.subheadline)
          Text(kitchen.model.text("今天这道菜，味道怎么样？", "How did it taste?")).padding(.top, 6)
          HStack(spacing: 12) {
            feedback(0, "Not for us".phoneText, "hand.thumbsdown")
            feedback(1, kitchen.model.text("还不错", "Okay"), "face.smiling")
            feedback(2, "Love it".phoneText, "heart")
          }.sensoryFeedback(.selection, trigger: mood)
          if rating != nil && kitchen.online {
            if failed {
              Button("Try again") { attempt += 1 }
            } else if response.isEmpty {
              ProgressView()
            } else {
              Text(response).accessibilityIdentifier("cooking-feedback").padding().id("feedback")
            }
          }
        }.task(id: attempt) {
          guard let rating, kitchen.online else { return }
          failed = false
          response = ""
          do {
            response = try await kitchen.model.api.feedback(
              recipe: recipe, liked: rating, locale: kitchen.model.locale)
          } catch { if !Task.isCancelled { failed = true } }
        }.padding(.horizontal, 22).frame(maxWidth: .infinity)
      }.onChange(of: response) {
        if !response.isEmpty {
          withAnimation(reduce ? nil : .smooth) { proxy.scrollTo("feedback", anchor: .bottom) }
        }
      }
    }.safeAreaInset(edge: .bottom) {
      Button {
        dismiss()
        if kitchen.tab == .search { kitchen.opened = nil }
      } label: {
        HStack {
          Text(
            kitchen.tab == .search
              ? kitchen.model.text("回到 Chat", "Back to Chat") : "Done".phoneText)
          Image(systemName: "arrow.right")
        }.frame(maxWidth: .infinity, minHeight: 56)
      }.storyPrimary().padding().background(Color.kitchenGreen)
    }.foregroundStyle(.white).background(Color.kitchenGreen.ignoresSafeArea())
      .onAppear { appeared = true }.sensoryFeedback(.success, trigger: appeared)
  }
}

private struct StepQuestions: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.dismiss) private var dismiss
  let recipe: RecipeSummary
  let step: CookingStep
  @State private var speech = SpeechRecognizerService()
  @State private var player = SpeechPlaybackService()
  @State private var draft = ""
  @State private var history = [[String: String]]()
  @State private var active: Task<Void, Never>?
  @State private var reply = ""
  @State private var activity = ReplyProgress()
  @State private var prompt = ""
  @State private var failed = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          Text(step.title.phoneText).font(.title2.bold())
          Text(step.sharedInstruction ?? step.adultLine ?? "").foregroundStyle(.secondary)
          ForEach(history.indices, id: \.self) { i in
            let message = history[i]
            let user = message["role"] == "user"
            Text(message["text"] ?? "").padding(12)
              .background(
                user ? Color.avocado.opacity(0.12) : Color(.secondarySystemBackground),
                in: .rect(cornerRadius: 16)
              )
              .frame(maxWidth: .infinity, alignment: user ? .trailing : .leading)
          }
          if active != nil {
            Text(prompt).frame(maxWidth: .infinity, alignment: .trailing)
            ReplyActivity(
              progress: activity, fallback: kitchen.model.text("正在查看当前步骤…", "Reviewing this step…"))
            if !reply.isEmpty { Text(reply) }
            Button("Stop") { cancel() }
          } else if failed {
            Button("Try again") { send(prompt) }
          } else if let last = history.last?["text"] {
            Button("Read aloud", systemImage: "speaker.wave.2") {
              player.speak(last, locale: kitchen.voiceLocale)
            }
          }
          if let error = speech.errorMessage { Text(error.phoneText) }
        }.padding()
      }.defaultScrollAnchor(.bottom, for: .sizeChanges)
        .navigationTitle("Ask Murphy").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Done") { dismiss() } }
        .safeAreaInset(edge: .bottom) {
          HStack {
            TextField("Question about this step", text: $draft, axis: .vertical).lineLimit(1...4)
              .accessibilityIdentifier("step-question")
            Button {
              speech.toggle(locale: Locale(identifier: kitchen.voiceLocale)) { draft = $0 }
            } label: {
              Image(systemName: speech.isListening ? "stop.circle.fill" : "mic")
            }.accessibilityLabel("Dictate")
            Button {
              send(draft)
            } label: {
              Image(systemName: "arrow.up.circle.fill").font(.title)
            }
            .accessibilityLabel("Send")
            .disabled(
              active != nil || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || draft.count > 500)
          }.padding().background(.bar)
        }
    }.onDisappear { cancel() }
  }

  private func cancel() {
    if speech.isListening { speech.stop() }
    player.stop()
    active?.cancel()
    active = nil
  }
  private func send(_ question: String) {
    cancel()
    activity = ReplyProgress()
    prompt = question
    failed = false
    reply = ""
    draft = ""
    active = Task {
      defer { if !Task.isCancelled { active = nil } }
      do {
        let stream = try await kitchen.model.api.ask(
          recipe: recipe, step: step, history: history, question: question,
          allergens: kitchen.model.exclusions, locale: kitchen.model.locale)
        for try await event in stream {
          try Task.checkCancellation()
          if event.type == "error" { throw URLError(.cannotParseResponse) }
          activity.record(event)
          reply += event.delta ?? ""
        }
        try Task.checkCancellation()
        guard !reply.isEmpty else { throw URLError(.cannotParseResponse) }
        history.append(["role": "user", "text": question])
        history.append(["role": "assistant", "text": String(reply.prefix(600))])
        history = Array(history.suffix(8))
        if kitchen.prefs.autoRead { player.speak(reply, locale: kitchen.voiceLocale) }
      } catch { if !Task.isCancelled { failed = true } }
    }
  }
}
