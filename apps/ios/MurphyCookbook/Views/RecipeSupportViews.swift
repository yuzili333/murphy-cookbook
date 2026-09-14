import AVKit
import MurphyCore
import Observation
import SwiftUI
import UIKit

struct NameLearningView: View {
  let model: AppModel
  let recipe: RecipeSummary
  @Environment(\.dismiss) private var dismiss
  @State private var speech = SpeechPlaybackService()
  @ScaledMetric(relativeTo: .largeTitle) private var characterSize = 64.0

  var body: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 16) {
        ForEach(RecipePronunciation.characters(for: recipe)) { item in
          Button {
            speech.speak(
              [item.character, item.pinyin, item.hint]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: "，"),
              locale: "zh-CN"
            )
          } label: {
            VStack(spacing: 8) {
              if model.pronunciationEnabled, !item.pinyin.isEmpty {
                Text(item.pinyin)
                  .font(.headline)
                  .foregroundStyle(MurphyTheme.pink)
                  .accessibilityIdentifier("name-learning-pinyin-\(item.index)")
              }
              Text(item.character)
                .font(.system(size: characterSize, weight: .bold, design: .rounded))
              if let strokes = item.strokes, let structure = item.structure {
                Text("\(strokes) \(model.text("画", "strokes")) · \(structure)")
                  .font(.caption)
              }
              if let hint = item.hint, !hint.isEmpty {
                Text(hint)
                  .font(.caption)
                  .foregroundStyle(.secondary)
              }
            }
            .frame(maxWidth: .infinity, minHeight: 180)
            .murphyStorybookCard(radius: 20, padding: 14)
          }
          .buttonStyle(.plain)
        }
      }
      .padding()
    }
    .background(StorybookBackdrop())
    .tint(MurphyTheme.primary)
    .navigationTitle(recipe.name)
    .toolbar {
      ToolbarItem(placement: .confirmationAction) {
        Button(model.text("完成", "Done")) { dismiss() }
      }
    }
  }
}

struct RecipeVideoView: View {
  let model: AppModel
  let video: CookingVideo
  @Environment(\.dismiss) private var dismiss
  @State private var playerModel: RecipeVideoPlayerModel?

  var body: some View {
    ZStack {
      StorybookBackdrop()

      if let playerModel {
        RecipeVideoPlayerContent(
          appModel: model,
          playerModel: playerModel,
          video: video
        )
      } else {
        ContentUnavailableView(
          model.text("视频地址无效", "Invalid Video URL"),
          systemImage: "exclamationmark.triangle"
        )
      }
    }
    .navigationTitle(video.recipeName)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .confirmationAction) {
        Button(model.text("完成", "Done")) { dismiss() }
      }
    }
    .task(id: video.videoURL) {
      playerModel?.stop()
      guard
        let url = URL(string: video.videoURL),
        let scheme = url.scheme?.lowercased(),
        scheme == "https" || scheme == "http" || scheme == "file"
      else {
        playerModel = nil
        return
      }

      let newPlayerModel = RecipeVideoPlayerModel(
        url: url,
        fallbackDuration: Double(video.durationSeconds)
      )
      playerModel = newPlayerModel
      newPlayerModel.startMonitoring()
    }
    .onDisappear {
      playerModel?.stop()
    }
  }
}

@MainActor
@Observable
final class RecipeVideoPlayerModel {
  static let playbackRates: [Float] = [0.5, 0.75, 1, 1.25, 1.5, 2]

  let player: AVPlayer
  private(set) var currentTime = 0.0
  private(set) var duration: Double
  private(set) var isPlaying = false
  private(set) var isLoading = true
  private(set) var isMuted = false
  private(set) var volume: Float = 1
  private(set) var playbackRate: Float = 1
  private(set) var errorMessage: String?

  @ObservationIgnored private let sourceURL: URL
  @ObservationIgnored private var monitorTask: Task<Void, Never>?

  init(url: URL, fallbackDuration: Double) {
    sourceURL = url
    duration = max(fallbackDuration, 0)
    player = AVPlayer(url: url)
    player.volume = volume
    player.actionAtItemEnd = .pause
  }

  func startMonitoring() {
    monitorTask?.cancel()
    monitorTask = Task { @MainActor [weak self] in
      while !Task.isCancelled {
        self?.refreshState()
        try? await Task.sleep(for: .milliseconds(200))
      }
    }
  }

  func togglePlayback() {
    if isPlaying {
      player.pause()
      isPlaying = false
      return
    }

    if duration > 0, currentTime >= duration - 0.25 {
      seek(to: 0)
    }
    player.playImmediately(atRate: playbackRate)
    isPlaying = true
  }

  func seek(by offset: Double) {
    seek(to: currentTime + offset)
  }

  func seek(to seconds: Double) {
    let upperBound = duration > 0 ? duration : seconds
    let target = min(max(seconds, 0), max(upperBound, 0))
    currentTime = target
    player.seek(
      to: CMTime(seconds: target, preferredTimescale: 600),
      toleranceBefore: .zero,
      toleranceAfter: .zero
    )
  }

  func setPlaybackRate(_ rate: Float) {
    guard Self.playbackRates.contains(rate) else { return }
    playbackRate = rate
    if isPlaying {
      player.rate = rate
    }
  }

  func toggleMute() {
    isMuted.toggle()
    player.isMuted = isMuted
  }

  func setVolume(_ newVolume: Float) {
    volume = min(max(newVolume, 0), 1)
    player.volume = volume
    if volume > 0, isMuted {
      isMuted = false
      player.isMuted = false
    }
  }

  func reload() {
    player.pause()
    player.replaceCurrentItem(with: AVPlayerItem(url: sourceURL))
    currentTime = 0
    errorMessage = nil
    isLoading = true
    isPlaying = false
  }

  func stop() {
    monitorTask?.cancel()
    monitorTask = nil
    player.pause()
    isPlaying = false
  }

  private func refreshState() {
    guard let item = player.currentItem else { return }

    switch item.status {
    case .failed:
      errorMessage = item.error?.localizedDescription
      isLoading = false
      isPlaying = false
    case .readyToPlay:
      errorMessage = nil
      isLoading = player.timeControlStatus == .waitingToPlayAtSpecifiedRate
    case .unknown:
      isLoading = true
    @unknown default:
      isLoading = false
    }

    let itemDuration = item.duration.seconds
    if itemDuration.isFinite, itemDuration > 0 {
      duration = itemDuration
    }

    let playerTime = player.currentTime().seconds
    if playerTime.isFinite {
      currentTime = min(max(playerTime, 0), max(duration, playerTime))
    }
    isPlaying = player.timeControlStatus == .playing

    if duration > 0, currentTime >= duration - 0.1, player.timeControlStatus != .playing {
      isPlaying = false
    }
  }
}

private struct RecipeVideoPlayerContent: View {
  let appModel: AppModel
  let playerModel: RecipeVideoPlayerModel

  let video: CookingVideo

  var body: some View {
    GeometryReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          videoHeader
          playerSurface
            .frame(maxWidth: preferredPlayerWidth(in: proxy.size))
            .frame(maxWidth: .infinity)
          RecipeVideoControls(appModel: appModel, playerModel: playerModel)
        }
        .frame(maxWidth: 1_120)
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
  }

  private var videoHeader: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(video.recipeName)
        .font(.system(.title2, design: .rounded, weight: .bold))
        .foregroundStyle(.primary)

      HStack(spacing: 8) {
        if video.durationSeconds > 0 {
          metadataPill(
            title: VideoTimeFormatter.string(seconds: Double(video.durationSeconds)),
            systemImage: "clock"
          )
        }
        if !video.resolution.isEmpty {
          metadataPill(title: video.resolution, systemImage: "sparkles.tv")
        }
      }
    }
  }

  private var playerSurface: some View {
    ZStack {
      AVPlayerSurface(player: playerModel.player)

      if playerModel.isLoading {
        VStack(spacing: 10) {
          ProgressView()
            .tint(.white)
          Text(appModel.text("正在准备烹饪视频…", "Preparing cooking video…"))
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
        }
        .padding(18)
        .background(.black.opacity(0.55), in: .rect(cornerRadius: 16))
        .accessibilityIdentifier("video-loading")
      } else if let errorMessage = playerModel.errorMessage {
        VStack(spacing: 12) {
          Image(systemName: "exclamationmark.triangle.fill")
            .font(.title2)
            .foregroundStyle(MurphyTheme.honey)
          Text(appModel.text("视频暂时无法播放", "Video unavailable"))
            .font(.headline)
            .foregroundStyle(.white)
          Text(errorMessage)
            .font(.caption)
            .foregroundStyle(.white.opacity(0.8))
            .multilineTextAlignment(.center)
            .lineLimit(2)
          Button(appModel.text("重新加载", "Reload"), systemImage: "arrow.clockwise") {
            playerModel.reload()
          }
          .buttonStyle(.borderedProminent)
          .tint(MurphyTheme.primary)
          .accessibilityIdentifier("video-reload")
        }
        .padding(20)
      } else if !playerModel.isPlaying {
        Button {
          playerModel.togglePlayback()
        } label: {
          Image(systemName: "play.fill")
            .font(.system(size: 30, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 72, height: 72)
            .background(MurphyTheme.primary, in: .circle)
            .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(appModel.text("播放", "Play"))
        .accessibilityIdentifier("video-center-play")
      }
    }
    .aspectRatio(16 / 9, contentMode: .fit)
    .frame(maxWidth: .infinity)
    .background(.black)
    .compositingGroup()
    .clipShape(.rect(cornerRadius: MurphyTheme.cardRadius))
    .overlay {
      RoundedRectangle(cornerRadius: MurphyTheme.cardRadius)
        .stroke(MurphyTheme.pageEdge.opacity(0.9), lineWidth: 1)
    }
    .shadow(color: MurphyTheme.shadow, radius: 14, y: 7)
  }

  private func preferredPlayerWidth(in containerSize: CGSize) -> CGFloat {
    let availableWidth = max(containerSize.width - 48, 280)
    let heightConstrainedWidth = max(containerSize.height * 0.49 * 16 / 9, 500)
    return min(availableWidth, heightConstrainedWidth, 1_120)
  }

  private func metadataPill(title: String, systemImage: String) -> some View {
    Label(title, systemImage: systemImage)
      .font(.caption.weight(.semibold))
      .foregroundStyle(MurphyTheme.jam)
      .padding(.horizontal, 11)
      .padding(.vertical, 7)
      .background(MurphyTheme.softSurface, in: .capsule)
      .overlay {
        Capsule().stroke(MurphyTheme.pageEdge.opacity(0.8), lineWidth: 1)
      }
  }
}

private struct RecipeVideoControls: View {
  let appModel: AppModel
  let playerModel: RecipeVideoPlayerModel

  @State private var isScrubbing = false
  @State private var scrubbedTime = 0.0

  var body: some View {
    VStack(spacing: 16) {
      timeline

      ViewThatFits(in: .horizontal) {
        wideControls
        compactControls
      }
    }
    .murphyStorybookCard(radius: MurphyTheme.cardRadius, padding: 18)
    .onChange(of: playerModel.currentTime) { _, newValue in
      if !isScrubbing {
        scrubbedTime = newValue
      }
    }
  }

  private var timeline: some View {
    VStack(spacing: 4) {
      Slider(
        value: Binding(
          get: { isScrubbing ? scrubbedTime : playerModel.currentTime },
          set: { scrubbedTime = $0 }
        ),
        in: 0...max(playerModel.duration, 1),
        onEditingChanged: { editing in
          isScrubbing = editing
          if !editing {
            playerModel.seek(to: scrubbedTime)
          }
        }
      )
      .tint(MurphyTheme.primary)
      .accessibilityLabel(appModel.text("播放进度", "Playback progress"))
      .accessibilityValue(VideoTimeFormatter.string(seconds: displayedTime))
      .accessibilityIdentifier("video-progress")

      HStack {
        Text(VideoTimeFormatter.string(seconds: displayedTime))
        Spacer()
        Text("−\(VideoTimeFormatter.string(seconds: remainingTime))")
      }
      .font(.caption.monospacedDigit())
      .foregroundStyle(.secondary)
    }
  }

  private var wideControls: some View {
    HStack(spacing: 16) {
      volumeControls
      Spacer(minLength: 16)
      transportControls
      Spacer(minLength: 16)
      playbackRateMenu
    }
  }

  private var compactControls: some View {
    VStack(spacing: 14) {
      transportControls
      HStack(spacing: 18) {
        volumeControls
        Spacer(minLength: 8)
        playbackRateMenu
      }
    }
  }

  private var transportControls: some View {
    HStack(spacing: 14) {
      Button {
        playerModel.seek(by: -10)
      } label: {
        Image(systemName: "gobackward.10")
      }
      .buttonStyle(VideoSecondaryButtonStyle())
      .accessibilityLabel(appModel.text("后退 10 秒", "Back 10 seconds"))
      .accessibilityIdentifier("video-seek-backward")

      Button {
        playerModel.togglePlayback()
      } label: {
        Image(systemName: playerModel.isPlaying ? "pause.fill" : "play.fill")
          .font(.title3.weight(.bold))
          .frame(width: 58, height: 58)
          .foregroundStyle(.white)
          .background(MurphyTheme.primary, in: .circle)
          .shadow(color: MurphyTheme.primary.opacity(0.25), radius: 8, y: 3)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(
        playerModel.isPlaying
          ? appModel.text("暂停", "Pause")
          : appModel.text("播放", "Play")
      )
      .accessibilityIdentifier("video-play-pause")

      Button {
        playerModel.seek(by: 10)
      } label: {
        Image(systemName: "goforward.10")
      }
      .buttonStyle(VideoSecondaryButtonStyle())
      .accessibilityLabel(appModel.text("快进 10 秒", "Forward 10 seconds"))
      .accessibilityIdentifier("video-seek-forward")
    }
  }

  private var volumeControls: some View {
    HStack(spacing: 8) {
      Button {
        playerModel.toggleMute()
      } label: {
        Image(systemName: volumeSymbol)
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .foregroundStyle(MurphyTheme.jam)
      .accessibilityLabel(
        playerModel.isMuted
          ? appModel.text("打开声音", "Unmute")
          : appModel.text("静音", "Mute")
      )
      .accessibilityIdentifier("video-mute")

      Slider(
        value: Binding(
          get: { Double(playerModel.volume) },
          set: { playerModel.setVolume(Float($0)) }
        ),
        in: 0...1
      )
      .frame(width: 120)
      .tint(MurphyTheme.herb)
      .accessibilityLabel(appModel.text("音量", "Volume"))
      .accessibilityIdentifier("video-volume")
    }
  }

  private var playbackRateMenu: some View {
    Menu {
      ForEach(RecipeVideoPlayerModel.playbackRates, id: \.self) { rate in
        Button {
          playerModel.setPlaybackRate(rate)
        } label: {
          if rate == playerModel.playbackRate {
            Label(rateLabel(rate), systemImage: "checkmark")
          } else {
            Text(rateLabel(rate))
          }
        }
      }
    } label: {
      Label(rateLabel(playerModel.playbackRate), systemImage: "speedometer")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(MurphyTheme.jam)
        .frame(minWidth: 82, minHeight: 44)
        .padding(.horizontal, 8)
        .background(MurphyTheme.softSurface, in: .capsule)
        .overlay {
          Capsule().stroke(MurphyTheme.pageEdge, lineWidth: 1)
        }
    }
    .accessibilityLabel(appModel.text("播放速度", "Playback speed"))
    .accessibilityValue(rateLabel(playerModel.playbackRate))
    .accessibilityIdentifier("video-speed")
  }

  private var displayedTime: Double {
    isScrubbing ? scrubbedTime : playerModel.currentTime
  }

  private var remainingTime: Double {
    max(playerModel.duration - displayedTime, 0)
  }

  private var volumeSymbol: String {
    if playerModel.isMuted || playerModel.volume == 0 { return "speaker.slash.fill" }
    if playerModel.volume < 0.34 { return "speaker.wave.1.fill" }
    if playerModel.volume < 0.67 { return "speaker.wave.2.fill" }
    return "speaker.wave.3.fill"
  }

  private func rateLabel(_ rate: Float) -> String {
    rate == rate.rounded() ? "\(Int(rate))×" : "\(rate.formatted())×"
  }
}

private struct VideoSecondaryButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.title3.weight(.semibold))
      .foregroundStyle(MurphyTheme.jam)
      .frame(width: 48, height: 48)
      .background(
        configuration.isPressed ? MurphyTheme.userBubble : MurphyTheme.softSurface,
        in: .circle
      )
      .overlay {
        Circle().stroke(MurphyTheme.pageEdge, lineWidth: 1)
      }
      .scaleEffect(configuration.isPressed ? 0.96 : 1)
      .animation(.snappy(duration: 0.16), value: configuration.isPressed)
  }
}

private struct AVPlayerSurface: UIViewRepresentable {
  let player: AVPlayer

  func makeUIView(context: Context) -> PlayerSurfaceView {
    let view = PlayerSurfaceView()
    view.backgroundColor = .black
    view.playerLayer.videoGravity = .resizeAspect
    view.playerLayer.player = player
    view.isAccessibilityElement = true
    view.accessibilityIdentifier = "video-surface"
    view.accessibilityLabel = "Video"
    return view
  }

  func updateUIView(_ uiView: PlayerSurfaceView, context: Context) {
    if uiView.playerLayer.player !== player {
      uiView.playerLayer.player = player
    }
  }
}

private final class PlayerSurfaceView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }

  var playerLayer: AVPlayerLayer {
    guard let layer = layer as? AVPlayerLayer else {
      preconditionFailure("PlayerSurfaceView requires AVPlayerLayer")
    }
    return layer
  }
}

enum VideoTimeFormatter {
  static func string(seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let totalSeconds = Int(seconds.rounded(.down))
    let hours = totalSeconds / 3_600
    let minutes = (totalSeconds % 3_600) / 60
    let remainingSeconds = totalSeconds % 60

    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
    }
    return String(format: "%d:%02d", minutes, remainingSeconds)
  }
}
