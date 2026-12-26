import MurphyCore
import SwiftUI

// Preview pages are independent of the persisted cooking session.
struct StepStory: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var phase
  @State private var voice = SpeechPlaybackService()
  @State private var page = 0
  let recipe: RecipeSummary
  let steps: [CookingStep]
  var showChapters = false

  var body: some View {
    if !steps.isEmpty {
      let index = min(page, steps.count - 1)
      let step = steps[index]
      VStack(spacing: 10) {
        VStack(alignment: .leading, spacing: 10) {
          StoryProgress(index: index, count: steps.count)
          HStack {
            Text("Step \(index + 1) of \(steps.count)").font(.subheadline.bold())
            Spacer()
            Button {
              voice.speak(step.spoken, locale: kitchen.voiceLocale)
            } label: {
              Image(systemName: "speaker.wave.2").storyCircle()
            }.accessibilityLabel("Read step aloud")
          }
          if recipe.bundledDish == nil {
            StepIllustration(step: step).frame(height: 104).id(index)
          } else {
            Spacer(minLength: 94)
          }
          VStack(alignment: .leading, spacing: 8) {
            Text(step.title.phoneText).font(.title.bold()).tracking(-0.7)
            StepActions(step: step, compact: true)
          }
          .fixedSize(horizontal: false, vertical: true)
          .shadow(color: .black.opacity(0.68), radius: 2, y: 1)
          .id(index).transition(.opacity)
          HStack {
            Button {
              move(index - 1)
            } label: {
              Image(systemName: "arrow.left").storyCircle()
            }.accessibilityLabel("Back").disabled(index == 0).opacity(index == 0 ? 0.5 : 1)
            Spacer()
            Button {
              move(index == steps.count - 1 ? 0 : index + 1)
            } label: {
              if index == steps.count - 1 {
                Label(kitchen.model.text("再看一遍", "Replay"), systemImage: "arrow.counterclockwise")
              } else {
                HStack {
                  Text("Next step")
                  Image(systemName: "arrow.right")
                }
              }
            }.storyPrimary().accessibilityLabel(
              index == steps.count - 1
                ? kitchen.model.text("再看一遍", "Replay")
                : kitchen.model.text("预览下一步", "Preview next step")
            ).accessibilityIdentifier("preview-next")
          }.padding(.top, 10)
        }
        .padding(20).frame(maxWidth: .infinity, minHeight: 392)
        .foregroundStyle(.white)
        .background { StepBackdrop(recipe: recipe, index: index) }
        .clipShape(.rect(cornerRadius: 28))
        .contentShape(Rectangle())
        .stepSwipe { move(index + $0) }
        .sensoryFeedback(.selection, trigger: index)
        if showChapters {
          ScrollViewReader { proxy in
            ScrollView(.horizontal) {
              HStack(spacing: 8) {
                ForEach(steps.indices, id: \.self) { i in
                  Button {
                    move(i)
                  } label: {
                    Text(String(format: "%02d  ", i + 1) + steps[i].title.phoneText)
                      .font(.footnote.bold()).lineLimit(1)
                      .frame(minWidth: 94, minHeight: 44)
                      .overlay(alignment: .bottom) {
                        Capsule().fill(Color.avocado).frame(height: 2)
                          .opacity(index == i ? 1 : 0.12)
                      }
                  }.opacity(index == i ? 1 : 0.65)
                    .accessibilityAddTraits(index == i ? .isSelected : []).id(i)
                }
              }
            }.scrollIndicators(.hidden)
              .onChange(of: index) {
                withAnimation(reduce ? nil : .smooth) { proxy.scrollTo(index, anchor: .center) }
              }
          }
        }
      }.buttonStyle(.plain)
        .onDisappear { voice.stop() }
        .onChange(of: phase) { if phase != .active { voice.stop() } }
        .onChange(of: kitchen.tab) { voice.stop() }
        .onChange(of: kitchen.opened) { voice.stop() }
    }
  }

  private func move(_ target: Int) {
    guard steps.indices.contains(target) else { return }
    voice.stop()
    withAnimation(reduce ? nil : .smooth(duration: 0.33)) { page = target }
  }
}

struct StoryProgress: View {
  let index: Int
  let count: Int
  var body: some View {
    HStack(spacing: 5) {
      ForEach(0..<count, id: \.self) { i in
        Capsule().fill(i <= index ? Color.lime : .white.opacity(0.36)).frame(height: 4)
      }
    }.accessibilityHidden(true)
  }
}

struct StepIllustration: View {
  let step: CookingStep
  var body: some View {
    Image(step.cookingIcon).resizable().scaledToFit()
      .foregroundStyle(Color.lime).padding(6)
      .frame(maxWidth: .infinity).accessibilityHidden(true)
  }
}

struct StepBackdrop: View {
  let recipe: RecipeSummary
  let index: Int
  var body: some View {
    Color.kitchenGreen.overlay {
      if let dish = recipe.bundledDish, dish.stepImages.indices.contains(index) {
        Image(dish.stepImages[index]).resizable().scaledToFill()
          .id(index).transition(.opacity)
      } else {
        // Generated recipes have no verified step photography.
        LinearGradient(
          colors: [.init(red: 0.47, green: 0.65, blue: 0.44), .kitchenGreen],
          startPoint: .topLeading, endPoint: .bottomTrailing
        )
      }
    }.clipped()
      .overlay {
        LinearGradient(
          stops: [
            .init(color: .black.opacity(0.63), location: 0),
            .init(color: .clear, location: 0.31),
            .init(color: .black.opacity(0.30), location: 0.43),
            .init(color: .black.opacity(0.73), location: 0.65),
            .init(color: Color(red: 0.025, green: 0.10, blue: 0.075), location: 1),
          ], startPoint: .top, endPoint: .bottom)
      }
      .accessibilityHidden(true).allowsHitTesting(false)
  }
}

extension CookingStep {
  var adultInstruction: String {
    parentAction?.nonEmpty?.phoneText ?? "Ask an adult to handle this step.".phoneText
  }

  private static let icons = [
    (["wash", "rinse", "洗"], "PhSparkleDuotone"),
    (["wait", "chill", "cool", "冷藏", "等待"], "PhClockDuotone"),
    (["cut", "slice", "chop", "dice", "切", "削"], "PhForkKnifeDuotone"),
    (["serve", "mix", "stir", "碗", "拌", "盛"], "PhBowlFoodDuotone"),
  ]
  fileprivate var cookingIcon: String {
    let text = (title + " " + description).lowercased()
    return Self.icons.first { words, _ in words.contains { text.contains($0) } }?.1
      ?? "PhCookingPotDuotone"
  }
}

extension View {
  func stepSwipe(_ move: @escaping (Int) -> Void) -> some View {
    simultaneousGesture(
      DragGesture(minimumDistance: 26).onEnded { value in
        let delta = value.translation
        guard abs(delta.width) > 50, abs(delta.width) > 1.5 * abs(delta.height) else { return }
        move(delta.width < 0 ? 1 : -1)
      })
  }
  func storyCircle() -> some View {
    font(.headline).frame(width: 46, height: 46).background(.white.opacity(0.16), in: Circle())
  }
  func storyPrimary() -> some View {
    font(.headline).foregroundStyle(Color.kitchenGreen).padding(.horizontal, 22)
      .frame(minHeight: 46).background(Color.lime, in: Capsule()).buttonStyle(.plain)
  }
}
