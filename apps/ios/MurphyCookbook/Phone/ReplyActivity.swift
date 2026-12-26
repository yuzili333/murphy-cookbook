import MurphyCore
import SwiftUI

struct ReplyAvatar: View {
  @Environment(\.accessibilityReduceMotion) private var reduce
  let active: Bool

  var body: some View {
    Image("MurphyBadge").resizable().frame(width: 33, height: 33).clipShape(Circle())
      .phaseAnimator(active && !reduce ? [false, true] : [false]) { badge, pulse in
        badge.scaleEffect(pulse ? 1.06 : 1)
          .background(Circle().fill(Color.avocado.opacity(pulse ? 0.09 : 0)).padding(-5))
      } animation: { _ in
        .easeInOut(duration: 1.15)
      }
      .accessibilityHidden(true)
  }
}

struct ReplyActivity: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var expanded = false
  let progress: ReplyProgress
  var fallback: String = ""
  var offline: (() -> Void)? = nil

  private var model: AppModel { kitchen.model }
  private var active: Bool { progress.duration == nil }
  private var status: String {
    guard let stage = progress.stages.last else { return fallback }
    if stage.code == "reply" { return model.text("正在继续回复…", "Still replying…") }
    return stage.message
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let duration = progress.duration {
        let seconds = String(format: "%.1f", duration)
        toggle(model.text("已完成 · 用时 \(seconds) 秒", "Completed in \(seconds)s"), seconds: nil)
      } else {
        TimelineView(.periodic(from: progress.started, by: 1)) { context in
          let elapsed = progress.seconds(at: context.date)
          VStack(alignment: .leading, spacing: 6) {
            toggle(status, seconds: elapsed >= 8 ? elapsed : nil)
            if elapsed >= 20 {
              Text(model.text("这次需要多等一会儿。", "This is taking a little longer."))
                .font(.footnote).foregroundStyle(.secondary)
              if let offline {
                Button(model.text("改用离线食谱", "Use offline recipes"), action: offline)
                  .font(.footnote.bold()).buttonStyle(.bordered).tint(.avocado)
                  .accessibilityIdentifier("progress-offline")
              }
            }
          }
        }
      }
      if expanded && !progress.stages.isEmpty {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(progress.stages.indices, id: \.self) { index in
            milestone(index)
          }
        }
        .padding(.horizontal, 13).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.avocado.opacity(0.055), in: .rect(cornerRadius: 17))
        .transition(reduce ? .opacity : .move(edge: .top).combined(with: .opacity))
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-stages")
      }
    }
    .onChange(of: active) { if !active { expanded = false } }
  }

  private func toggle(_ title: String, seconds: Int?) -> some View {
    Button {
      withAnimation(reduce ? nil : .snappy(duration: 0.26)) { expanded.toggle() }
    } label: {
      HStack(spacing: 7) {
        if active {
          Image(systemName: "waveform").symbolEffect(.variableColor.iterative, isActive: !reduce)
            .foregroundStyle(Color.avocado)
        } else {
          Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.avocado.opacity(0.76))
        }
        Text(title).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
          .contentTransition(.opacity).animation(
            reduce ? nil : .easeInOut(duration: 0.2), value: title)
        if let seconds {
          Text(model.text("\(seconds) 秒", "\(seconds)s")).monospacedDigit()
            .font(.caption).foregroundStyle(.secondary).fixedSize()
        }
        if !progress.stages.isEmpty {
          Image(systemName: "chevron.down").font(.caption2.bold()).rotationEffect(
            .degrees(expanded ? 180 : 0))
        }
      }
      .font(active ? .subheadline.weight(.medium) : .footnote)
      .foregroundStyle(active ? Color.avocado : Color.secondary)
      .frame(minHeight: 34, alignment: .leading).contentShape(Rectangle())
    }
    .buttonStyle(.plain).disabled(progress.stages.isEmpty)
    .accessibilityValue(expanded ? model.text("已展开", "Expanded") : model.text("已折叠", "Collapsed"))
    .accessibilityIdentifier(active ? "progress-active" : "progress-complete")
  }

  private func milestone(_ index: Int) -> some View {
    let stage = progress.stages[index]
    let current = active && index == progress.stages.count - 1
    return HStack(alignment: .center, spacing: 10) {
      ZStack {
        Rectangle().fill(Color.avocado.opacity(0.16)).frame(width: 1.5)
          .padding(.top, index == 0 ? 16 : 0)
          .padding(.bottom, index == progress.stages.count - 1 ? 16 : 0)
        Image(
          systemName: stage.code == "retry"
            ? "arrow.clockwise.circle.fill"
            : current ? "circle.inset.filled" : "checkmark.circle.fill"
        )
        .font(.system(size: 15)).symbolRenderingMode(.palette)
        .foregroundStyle(Color.avocado, Color.avocado.opacity(0.15))
        .background(.background, in: Circle())
      }.frame(width: 18)
      Text(stage.message).font(.footnote).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      Text(String(format: "%.1f", Double(stage.milliseconds) / 1000) + model.text(" 秒", "s"))
        .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
    }
    .frame(minHeight: 32).fixedSize(horizontal: false, vertical: true)
    .accessibilityElement(children: .combine)
  }
}

struct DirectionsActivity: View {
  @Environment(PhoneKitchen.self) private var kitchen
  let recipeID: String

  var body: some View {
    let model = kitchen.model
    VStack(alignment: .leading, spacing: 10) {
      if let progress = model.detailProgress[recipeID] {
        ReplyActivity(progress: progress, fallback: model.text("正在整理做法…", "Preparing directions…"))
      }
      if let latest = model.recipeDetailStreamingText[recipeID]?.split(separator: "\n").last {
        Text(String(latest)).font(.headline).foregroundStyle(Color.avocado)
      }
      Button("Stop") { model.cancelDetailGeneration(recipeID: recipeID) }
        .font(.subheadline).buttonStyle(.bordered)
    }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.avocado.opacity(0.05), in: .rect(cornerRadius: 22))
  }
}

// Recognition and transcription are single-response requests. Show only device-observed activity.
struct MediaActivity: View {
  @Environment(PhoneKitchen.self) private var kitchen
  @State private var start = Date.now
  let title: String
  var body: some View {
    TimelineView(.periodic(from: start, by: 1)) { clock in
      let elapsed = Int(clock.date.timeIntervalSince(start))
      HStack(spacing: 6) {
        Text(title)
        if elapsed >= 8 {
          Text(kitchen.model.text("\(elapsed) 秒", "\(elapsed)s")).monospacedDigit()
        }
        if elapsed >= 20 {
          Text(kitchen.model.text("仍在等待结果…", "Still waiting…")).foregroundStyle(.secondary)
        }
      }.font(.caption).foregroundStyle(Color.avocado)
    }
  }
}
