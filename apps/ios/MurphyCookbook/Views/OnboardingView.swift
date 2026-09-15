import MurphyCore
import SwiftUI
import UIKit

struct OnboardingView: View {
  let model: AppModel
  let onComplete: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var selection = 0

  private struct Scene: Identifiable {
    let id: Int
    let zhTitle: String
    let enTitle: String
    let zhImage: String
    let enImage: String
  }

  private let scenes = [
    Scene(
      id: 1,
      zhTitle: "走进热闹菜市场",
      enTitle: "Enter the Bustling Market",
      zhImage: "storyboard_01_image",
      enImage: "storyboard_01_image"
    ),
    Scene(
      id: 2,
      zhTitle: "识别食材",
      enTitle: "Recognize Ingredients",
      zhImage: "storyboard_02_image",
      enImage: "storyboard_02_image_en"
    ),
    Scene(
      id: 3,
      zhTitle: "科普食材知识",
      enTitle: "Learn Ingredient Knowledge",
      zhImage: "storyboard_03_image",
      enImage: "storyboard_03_image_en"
    ),
    Scene(
      id: 4,
      zhTitle: "推荐菜谱",
      enTitle: "Recommend Recipes",
      zhImage: "storyboard_04_image",
      enImage: "storyboard_04_image_en"
    ),
    Scene(
      id: 5,
      zhTitle: "亲子烹饪",
      enTitle: "Cook Together with Parents",
      zhImage: "storyboard_05_image",
      enImage: "storyboard_05_image_en"
    ),
    Scene(
      id: 6,
      zhTitle: "美味上桌",
      enTitle: "Enjoy the Meal Together",
      zhImage: "storyboard_06_image",
      enImage: "storyboard_06_image"
    ),
  ]

  var body: some View {
    GeometryReader { proxy in
      ZStack {
        OnboardingGridBackground()

        TabView(selection: $selection) {
          ForEach(Array(scenes.enumerated()), id: \.element.id) { index, scene in
            scenePage(scene, size: proxy.size)
              .tag(index)
              .accessibilityHidden(index != selection)
          }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .accessibilityIdentifier("onboarding-carousel")

        VStack {
          topControls(showSubtitle: proxy.size.width >= 700)
          Spacer()
          bottomControls
        }
        .padding(.horizontal, max(18, proxy.safeAreaInsets.leading + 18))
        .padding(.top, max(16, proxy.safeAreaInsets.top + 8))
        .padding(.bottom, max(20, proxy.safeAreaInsets.bottom + 14))

        HStack {
          navigationButton(
            systemName: "arrow.left",
            label: model.text("上一张分镜", "Previous scene"),
            identifier: "onboarding-previous"
          ) {
            goToScene(selection - 1)
          }
          Spacer()
          navigationButton(
            systemName: "arrow.right",
            label: model.text("下一张分镜", "Next scene"),
            identifier: "onboarding-next"
          ) {
            goToScene(selection + 1)
          }
        }
        .padding(.horizontal, max(24, proxy.safeAreaInsets.leading + 24))
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .ignoresSafeArea()
    .tint(MurphyTheme.pink)
  }

  private func scenePage(_ scene: Scene, size: CGSize) -> some View {
    let artHeight = min(size.height, size.width * 0.75)

    return VStack(spacing: 0) {
      Spacer(minLength: 0)
      ZStack(alignment: .bottomLeading) {
        BundledStoryboardImage(
          name: model.isEnglish ? scene.enImage : scene.zhImage,
          sceneID: scene.id
        )
          .scaledToFill()
          .frame(width: size.width, height: artHeight)
          .clipped()
          .accessibilityLabel(model.isEnglish ? scene.enTitle : scene.zhTitle)

        HStack(spacing: 10) {
          Text("\(twoDigit(scene.id)) / \(twoDigit(scenes.count))")
            .font(.caption.monospacedDigit().weight(.black))
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 10)
            .frame(minHeight: 30)
            .background(MurphyTheme.pink.opacity(0.75), in: Capsule())

          Text(model.isEnglish ? scene.enTitle : scene.zhTitle)
            .font(.system(.title, design: .rounded, weight: .black))
            .foregroundStyle(.white.opacity(0.88))
            .lineLimit(2)
            .shadow(color: .black.opacity(0.55), radius: 8, y: 2)
            .accessibilityIdentifier("onboarding-current-title")
        }
        .padding(.leading, max(48, size.width * 0.09))
        .padding(.bottom, min(max(86, artHeight * 0.12), 112))
      }
      .frame(width: size.width, height: artHeight)
      Spacer(minLength: 0)
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("onboarding-scene-\(scene.id)")
  }

  private func topControls(showSubtitle: Bool) -> some View {
    HStack(alignment: .top, spacing: 12) {
      HStack(spacing: 10) {
        Image("MurphyAvatar")
          .resizable()
          .scaledToFill()
          .frame(width: 40, height: 40)
          .clipShape(Circle())

        VStack(alignment: .leading, spacing: 2) {
          Text(model.text("小墨菲的美食宝典", "Murphy's Cookbook"))
            .font(.subheadline.weight(.black))
            .foregroundStyle(.black)
            .lineLimit(1)
          if showSubtitle {
            Text(
              model.text(
                "专为儿童设计的智能美食伙伴",
                "AI Recipe Buddy for Kids"
              )
            )
            .font(.caption2)
            .foregroundStyle(.black.opacity(0.66))
            .lineLimit(1)
          }
        }
      }
      .padding(.vertical, 7)
      .padding(.leading, 7)
      .padding(.trailing, 13)
      .background(.white.opacity(0.92), in: Capsule())
      .overlay { Capsule().stroke(.black.opacity(0.1), lineWidth: 1) }
      .shadow(color: .black.opacity(0.1), radius: 15, y: 7)
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("onboarding-brand")

      Spacer(minLength: 8)
      localeSwitch
    }
  }

  private var localeSwitch: some View {
    HStack(spacing: 5) {
      localeButton(title: "中文", locale: .zh, identifier: "onboarding-language-zh")
      Text("|")
        .font(.caption)
        .foregroundStyle(.black.opacity(0.2))
        .accessibilityHidden(true)
      localeButton(title: "EN", locale: .en, identifier: "onboarding-language-en")
    }
    .padding(5)
    .background(.white.opacity(0.94), in: Capsule())
    .overlay { Capsule().stroke(.black.opacity(0.1), lineWidth: 1) }
    .shadow(color: .black.opacity(0.1), radius: 15, y: 7)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(model.text("切换开屏页语言", "Switch opening language"))
  }

  private func localeButton(title: String, locale: AppLocale, identifier: String) -> some View {
    let isSelected = model.locale == locale
    return Button {
      model.setLocale(locale)
    } label: {
      Text(title)
        .font(.caption.weight(.black))
        .foregroundStyle(isSelected ? .white : .black.opacity(0.66))
        .frame(minWidth: 44, minHeight: 32)
        .padding(.horizontal, 4)
        .background(isSelected ? MurphyTheme.pink : .clear, in: Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier(identifier)
    .accessibilityValue(isSelected ? "selected" : "")
  }

  private func navigationButton(
    systemName: String,
    label: String,
    identifier: String,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Image(systemName: systemName)
        .font(.title3.weight(.black))
        .foregroundStyle(.black)
        .frame(width: 48, height: 48)
        .background(.white.opacity(0.76), in: Circle())
        .overlay { Circle().stroke(.black.opacity(0.1), lineWidth: 1) }
        .shadow(color: .black.opacity(0.12), radius: 16, y: 7)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
    .accessibilityIdentifier(identifier)
  }

  private var bottomControls: some View {
    ZStack(alignment: .trailing) {
      pageDots

      Button(action: onComplete) {
        Text(model.text("进入应用", "Enter Chatbox"))
          .font(.headline.weight(.black))
          .foregroundStyle(.white)
          .padding(.horizontal, 28)
          .frame(minWidth: 148, minHeight: 52)
          .background(.black, in: Capsule())
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("enter-app")
    }
  }

  private var pageDots: some View {
    HStack(spacing: 9) {
      ForEach(Array(scenes.enumerated()), id: \.element.id) { index, scene in
        pageButton(index: index, sceneID: scene.id)
      }
    }
    .padding(.horizontal, 7)
    .padding(.vertical, 5)
    .background(.white.opacity(0.52), in: Capsule())
    .frame(maxWidth: .infinity)
  }

  private func pageButton(index: Int, sceneID: Int) -> some View {
    let isSelected = index == selection
    let identifier = "onboarding-page-\(sceneID)"

    return Button {
      goToScene(index)
    } label: {
      Circle()
        .fill(isSelected ? MurphyTheme.pink : Color.black.opacity(0.14))
        .frame(width: 10, height: 10)
        .frame(width: 28, height: 28)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(pageAccessibilityLabel(sceneID))
    .accessibilityIdentifier(identifier)
    .accessibilityValue(isSelected ? "current" : "")
  }

  private func goToScene(_ index: Int) {
    let destination = (index + scenes.count) % scenes.count
    if reduceMotion {
      selection = destination
    } else {
      withAnimation(.snappy(duration: 0.36)) {
        selection = destination
      }
    }
  }

  private func twoDigit(_ value: Int) -> String {
    String(format: "%02d", value)
  }

  private func pageAccessibilityLabel(_ sceneID: Int) -> String {
    model.text("跳转到第 \(sceneID) 张分镜", "Go to scene \(sceneID)")
  }
}

private struct OnboardingGridBackground: View {
  var body: some View {
    Canvas { context, size in
      var path = Path()
      stride(from: 0.0, through: size.width, by: 38).forEach { x in
        path.move(to: CGPoint(x: x, y: 0))
        path.addLine(to: CGPoint(x: x, y: size.height))
      }
      stride(from: 0.0, through: size.height, by: 38).forEach { y in
        path.move(to: CGPoint(x: 0, y: y))
        path.addLine(to: CGPoint(x: size.width, y: y))
      }
      context.stroke(path, with: .color(.black.opacity(0.028)), lineWidth: 1)
    }
    .background(.white)
  }
}

private struct BundledStoryboardImage: View {
  let name: String
  let sceneID: Int

  var body: some View {
    if let path = Bundle.main.path(forResource: name, ofType: "png"),
       let image = UIImage(contentsOfFile: path)
    {
      Image(uiImage: image)
        .resizable()
        .accessibilityIdentifier("onboarding-scene-image-\(sceneID)")
    } else {
      Color.white
        .overlay {
          Image(systemName: "photo.badge.exclamationmark")
            .font(.largeTitle)
            .foregroundStyle(.black.opacity(0.3))
        }
        .accessibilityIdentifier("onboarding-scene-image-missing-\(sceneID)")
    }
  }
}
