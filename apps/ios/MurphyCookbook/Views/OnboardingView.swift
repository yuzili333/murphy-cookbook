import MurphyCore
import SwiftUI

struct OnboardingView: View {
  let model: AppModel
  let onComplete: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var selection = 0

  private struct Scene: Identifiable {
    let id: Int
    let zhTitle: String
    let enTitle: String
    let zhBody: String
    let enBody: String
    let zhImage: String
    let enImage: String
  }

  private let scenes = [
    Scene(
      id: 1, zhTitle: "走进热闹菜市场", enTitle: "Enter the Bustling Market", zhBody: "发现新鲜食材，探索它们的来源与营养。",
      enBody: "Discover fresh ingredients and learn where they come from.",
      zhImage: "storyboard_01_image", enImage: "storyboard_01_image"),
    Scene(
      id: 2, zhTitle: "识别食材", enTitle: "Recognize Ingredients", zhBody: "拍一张照片，让小墨菲帮你认出食材。",
      enBody: "Take a photo and let Murphy identify the ingredients.",
      zhImage: "storyboard_02_image", enImage: "storyboard_02_image_en"),
    Scene(
      id: 3, zhTitle: "科普食材知识", enTitle: "Learn Ingredient Knowledge", zhBody: "用孩子看得懂的卡片了解营养和搭配。",
      enBody: "Explore nutrition and pairings in kid-friendly cards.",
      zhImage: "storyboard_03_image", enImage: "storyboard_03_image_en"),
    Scene(
      id: 4, zhTitle: "推荐菜谱", enTitle: "Recommend Recipes", zhBody: "根据确认后的食材，推荐简单营养的菜谱。",
      enBody: "Find simple nutritious recipes for your ingredients.",
      zhImage: "storyboard_04_image", enImage: "storyboard_04_image_en"),
    Scene(
      id: 5, zhTitle: "亲子烹饪", enTitle: "Cook Together", zhBody: "明确孩子与家长的任务，安全地一步步完成。",
      enBody: "Follow safe steps with clear jobs for kids and parents.",
      zhImage: "storyboard_05_image", enImage: "storyboard_05_image_en"),
    Scene(
      id: 6, zhTitle: "美味上桌", enTitle: "Enjoy Together", zhBody: "把亲手完成的美味和全家人一起分享。",
      enBody: "Share the meal you made with the whole family.", zhImage: "storyboard_06_image",
      enImage: "storyboard_06_image"),
  ]

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Image("MurphyAvatar")
          .resizable()
          .scaledToFill()
          .frame(width: 52, height: 52)
          .clipShape(Circle())
        VStack(alignment: .leading) {
          Text(model.text("小墨菲的美食宝典", "Murphy's Cookbook"))
            .font(.system(.title2, design: .serif, weight: .bold))
          Text(model.text("专为儿童设计的智能美食伙伴", "An AI recipe buddy made for kids"))
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer()
      }
      .padding()

      TabView(selection: $selection) {
        ForEach(Array(scenes.enumerated()), id: \.element.id) { index, scene in
          VStack(spacing: 20) {
            Image(model.isEnglish ? scene.enImage : scene.zhImage)
              .resizable()
              .scaledToFit()
              .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
              .shadow(color: .black.opacity(0.1), radius: 18, y: 8)
              .accessibilityLabel(model.isEnglish ? scene.enTitle : scene.zhTitle)
            VStack(spacing: 8) {
              Text(String(format: "%02d / 06", scene.id))
                .font(.caption.monospacedDigit().bold())
                .foregroundStyle(MurphyTheme.pink)
              Text(model.isEnglish ? scene.enTitle : scene.zhTitle)
                .font(.system(.largeTitle, design: .serif, weight: .bold))
                .multilineTextAlignment(.center)
              Text(model.isEnglish ? scene.enBody : scene.zhBody)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            }
            .padding(.horizontal)
          }
          .padding(.horizontal, 40)
          .padding(.bottom, 20)
          .tag(index)
        }
      }
      .tabViewStyle(.page(indexDisplayMode: .always))
      .animation(reduceMotion ? nil : .snappy, value: selection)

      Button(action: onComplete) {
        Text(model.text("进入应用", "Enter Chatbox"))
          .font(.headline)
          .frame(maxWidth: 420)
          .padding()
      }
      .buttonStyle(MurphyPrimaryButtonStyle())
      .padding()
      .accessibilityIdentifier("enter-app")
    }
    .background(StorybookBackdrop())
    .tint(MurphyTheme.primary)
  }
}
