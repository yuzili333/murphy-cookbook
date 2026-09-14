import SwiftUI
import UIKit

enum MurphyTheme {
  static let primary = Color("BrandPink")
  static let pink = primary
  static let jam = Color.dynamic(light: 0xB84E5F, dark: 0xE17A8B)
  static let honey = Color.dynamic(light: 0xB86F08, dark: 0xE8A43B)
  static let herb = Color.dynamic(light: 0x3F7566, dark: 0x72AE9D)
  static let pumpkin = Color.dynamic(light: 0xB95F28, dark: 0xE58A54)
  static let vegetableYellow = Color.dynamic(light: 0x90610A, dark: 0xD5A343)
  static let vegetablePurple = Color.dynamic(light: 0x733F70, dark: 0xC68ABE)
  static let rootBeige = Color.dynamic(light: 0x806143, dark: 0xBFA17C)
  static let mushroomBrown = Color.dynamic(light: 0x704C3E, dark: 0xB68A78)
  static let vegetableTeal = Color.dynamic(light: 0x31777A, dark: 0x6BB2B4)

  static let background = Color.dynamic(light: 0xFFF8EA, dark: 0x1F1A1D)
  static let surface = Color.dynamic(light: 0xFFFEF8, dark: 0x2B2429)
  static let raisedSurface = Color.dynamic(light: 0xFFFFFF, dark: 0x352C32)
  static let softSurface = Color.dynamic(light: 0xF8EEE7, dark: 0x3A3035)
  static let userBubble = Color.dynamic(light: 0xF8DFE7, dark: 0x482B38)
  static let pageEdge = Color.dynamic(light: 0xEAD7B9, dark: 0x5B4A4C)
  static let fieldFill = Color.dynamic(light: 0xFFFEFB, dark: 0x30282D)
  static let shadow = Color.dynamic(light: 0x5A3239, dark: 0x000000)

  static let cardRadius: CGFloat = 22
  static let compactRadius: CGFloat = 16
}

enum MurphyLayoutMode: String, Sendable {
  case compact
  case landscape

  init(containerSize: CGSize) {
    let hasWideCanvas = containerSize.width > containerSize.height && containerSize.width >= 900
    self = hasWideCanvas ? .landscape : .compact
  }

  var contentMaxWidth: CGFloat {
    switch self {
    case .compact: 820
    case .landscape: 1_160
    }
  }

  var horizontalPadding: CGFloat {
    switch self {
    case .compact: 20
    case .landscape: 32
    }
  }
}

extension Color {
  fileprivate static func dynamic(light: UInt32, dark: UInt32) -> Color {
    Color(
      uiColor: UIColor { traits in
        UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
      })
  }
}

private extension UIColor {
  convenience init(rgb: UInt32) {
    self.init(
      red: CGFloat((rgb >> 16) & 0xFF) / 255,
      green: CGFloat((rgb >> 8) & 0xFF) / 255,
      blue: CGFloat(rgb & 0xFF) / 255,
      alpha: 1
    )
  }
}

struct MurphyStorybookCardModifier: ViewModifier {
  let radius: CGFloat
  let padding: CGFloat

  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    content
      .padding(padding)
      .background(MurphyTheme.surface, in: shape)
      .overlay {
        shape.stroke(MurphyTheme.pageEdge.opacity(0.72), lineWidth: 1)
      }
      .shadow(color: MurphyTheme.shadow.opacity(0.075), radius: 14, y: 6)
  }
}

extension View {
  func murphyStorybookCard(
    radius: CGFloat = MurphyTheme.cardRadius,
    padding: CGFloat = 18
  ) -> some View {
    modifier(MurphyStorybookCardModifier(radius: radius, padding: padding))
  }
}

struct MurphyPrimaryButtonStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.headline)
      .foregroundStyle(.white)
      .padding(.horizontal, 18)
      .frame(minHeight: 46)
      .background(MurphyTheme.primary, in: Capsule())
      .shadow(
        color: MurphyTheme.primary.opacity(configuration.isPressed ? 0.08 : 0.18),
        radius: configuration.isPressed ? 3 : 8,
        y: configuration.isPressed ? 1 : 4
      )
      .scaleEffect(configuration.isPressed ? 0.98 : 1)
      .opacity(isEnabled ? 1 : 0.45)
      .animation(reduceMotion ? nil : .smooth(duration: 0.18), value: configuration.isPressed)
  }
}

struct MurphyPillButtonStyle: ButtonStyle {
  let tint: Color
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.caption.weight(.semibold))
      .foregroundStyle(tint)
      .padding(.horizontal, 13)
      .frame(minHeight: 44)
      .background(tint.opacity(configuration.isPressed ? 0.16 : 0.10), in: Capsule())
      .overlay {
        Capsule().stroke(tint.opacity(0.16), lineWidth: 1)
      }
      .scaleEffect(configuration.isPressed ? 0.97 : 1)
      .opacity(isEnabled ? 1 : 0.45)
      .animation(reduceMotion ? nil : .smooth(duration: 0.16), value: configuration.isPressed)
  }
}

struct StorybookBackdrop: View {
  var body: some View {
    MurphyTheme.background
      .overlay(alignment: .topLeading) {
        DecorativeCorner(symbol: "leaf.fill", color: MurphyTheme.herb)
          .rotationEffect(.degrees(-28))
          .offset(x: -18, y: 42)
      }
      .overlay(alignment: .bottomTrailing) {
        DecorativeCorner(symbol: "fork.knife", color: MurphyTheme.honey)
          .rotationEffect(.degrees(14))
          .offset(x: 20, y: -96)
      }
      .ignoresSafeArea()
      .accessibilityHidden(true)
      .allowsHitTesting(false)
  }
}

private struct DecorativeCorner: View {
  let symbol: String
  let color: Color

  var body: some View {
    Image(systemName: symbol)
      .font(.system(size: 86, weight: .ultraLight))
      .symbolRenderingMode(.monochrome)
      .foregroundStyle(color.opacity(0.075))
      .frame(width: 130, height: 130)
  }
}
