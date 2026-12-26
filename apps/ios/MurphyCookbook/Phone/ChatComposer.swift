@preconcurrency import AVFoundation
import ImageIO
import MurphyCore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

private struct ComposerPhoto: Identifiable {
  enum Phase { case pending, failed, review, ready }
  let id = UUID()
  var source: PhotosPickerItem?
  var cameraData: Data?
  var jpeg: Data?
  var preview: UIImage?
  var ingredients: [Ingredient] = []
  var phase = Phase.pending

  // Bake in orientation and write pixels only. Never copy the source EXIF/GPS dictionary.
  nonisolated static func compress(_ source: Data) async -> Data? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 1280,
    ]
    let output = NSMutableData()
    guard let image = CGImageSourceCreateWithData(source as CFData, nil),
      let pixels = CGImageSourceCreateThumbnailAtIndex(image, 0, options as CFDictionary),
      let destination = CGImageDestinationCreateWithData(
        output, UTType.jpeg.identifier as CFString, 1, nil)
    else { return nil }
    CGImageDestinationAddImage(
      destination, pixels, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
    return CGImageDestinationFinalize(destination) ? output as Data : nil
  }
}

struct ChatComposer: View {
  @Binding var draft: String
  let busy: Bool
  let send: (String, [Data], Data?, [Ingredient]) -> Void
  let stop: () -> Void

  @Environment(PhoneKitchen.self) private var kitchen
  @Environment(\.scenePhase) private var scene
  @FocusState private var focused: Bool
  @State private var photos: [ComposerPhoto] = []
  @State private var selection: [PhotosPickerItem] = []
  @State private var showLibrary = false
  @State private var showCamera = false
  @State private var speech = SpeechRecognizerService()
  @State private var startingDictation = false
  @State private var recording: UUID?
  @State private var recorder: AVAudioRecorder?
  @State private var player: AVAudioPlayer?
  @State private var seconds = 0
  @State private var levels: [CGFloat] = []
  @State private var audio: Data?
  @State private var transcript = ""
  @State private var transcription: UUID?
  @State private var transcriptionFailed = false
  @State private var notice: String?

  private func text(_ zh: String, _ en: String) -> String { kitchen.model.text(zh, en) }
  private var offline: String { text("已离线，联网后请重试。", "You’re offline. Reconnect and retry.") }
  private var pendingPhoto: UUID? { photos.first { $0.phase == .pending }?.id }
  private var items: [Ingredient] {
    var names = Set<String>()
    return photos.filter { $0.phase == .ready }.flatMap(\.ingredients).filter {
      let key = ($0.normalizedName?.nonEmpty ?? $0.name).trimmingCharacters(
        in: .whitespacesAndNewlines)
      return !key.isEmpty && names.insert(key.lowercased()).inserted
    }
  }
  private var message: String {
    let value = [draft, transcript].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }.joined(separator: "\n")
    return value.isEmpty && !photos.isEmpty
      ? text("用这些食材可以做什么？", "What can I make with these ingredients?") : value
  }
  private var canSend: Bool {
    !message.isEmpty && message.utf16.count <= 2000 && !speech.isListening && !startingDictation
      && recording == nil && photos.allSatisfy { $0.phase == .ready }
      && (audio == nil
        || (transcription == nil
          && !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if !photos.isEmpty { photoStrip }
      if recording != nil { recordingControls }
      if audio != nil { audioPreview }
      if speech.isListening {
        Text(speech.transcript.nonEmpty ?? text("正在听… 再点一次结束", "Listening… Tap again to finish"))
          .lineLimit(3).font(.subheadline).padding(.horizontal, 12)
      }
      if message.utf16.count > 2000 {
        Text(text("消息最多 2000 字，请缩短后发送。", "Keep your message under 2,000 characters."))
          .font(.caption).foregroundStyle(.red)
      } else if let notice {
        Text(notice).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 10)
      }
      inputBar
    }
    .padding(.horizontal, 14).padding(.vertical, 8)
    .tint(.avocado)
    .photosPicker(
      isPresented: $showLibrary, selection: $selection, maxSelectionCount: max(1, 5 - photos.count),
      selectionBehavior: .ordered, matching: .images
    )
    .onChange(of: selection) { _, selected in
      guard !selected.isEmpty else { return }
      for item in selected.prefix(5 - photos.count) { photos.append(ComposerPhoto(source: item)) }
      selection = []
    }
    .fullScreenCover(isPresented: $showCamera) {
      CameraPicker { data in
        showCamera = false
        if photos.count < 5 { photos.append(ComposerPhoto(cameraData: data)) }
      }.ignoresSafeArea()
    }
    // Process one photo at a time so selecting five never exhausts the shared API limit.
    .task(id: pendingPhoto) { if let id = pendingPhoto { await recognize(id) } }
    .task(id: recording) { if let id = recording { await record(id) } }
    .task(id: transcription) { if let id = transcription { await transcribe(id) } }
    .task(id: player != nil) {
      while player?.isPlaying == true {
        do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
      }
      if !Task.isCancelled { player = nil }
    }
    .onChange(of: speech.errorMessage) { _, error in
      if error != nil {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        startingDictation = false
        notice = text("请在设置中允许使用麦克风和语音识别。", "Allow microphone and speech recognition in Settings.")
        speech.errorMessage = nil
      }
    }
    .onChange(of: speech.isListening) { _, active in
      startingDictation = false
      if !active {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      }
    }
    .onChange(of: scene) { _, phase in if phase == .background { stopMedia() } }
    .onChange(of: kitchen.tab) {
      if kitchen.tab != .search {
        focused = false
        stopMedia()
      }
    }
    .onDisappear { stopMedia() }
  }

  private func icon(_ asset: String, size: CGFloat = 23) -> some View {
    Image("Ph" + asset + "Regular").resizable().scaledToFit().frame(width: size, height: size)
      .frame(width: 44, height: 44).contentShape(Circle())
  }

  private var inputBar: some View {
    HStack(alignment: .bottom, spacing: 2) {
      Menu {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
          Button {
            openCamera()
          } label: {
            Label(text("拍照", "Take a photo"), image: "PhCameraRegular")
          }
        }
        Button {
          showLibrary = true
        } label: {
          Label(text("从相册选择", "Photo library"), image: "PhImagesRegular")
        }
      } label: {
        icon("Plus")
      }
      .accessibilityLabel(text("添加照片，最多五张", "Add up to five photos"))
      .accessibilityIdentifier("chat-attach")
      .disabled(photos.count >= 5 || recording != nil || speech.isListening || startingDictation)

      TextField(text("问问墨菲…", "Ask Murphy…"), text: $draft, axis: .vertical)
        .lineLimit(1...5).focused($focused).padding(.vertical, 11)
        .onChange(of: draft) {
          if draft == "I have " || draft == "我有" { focused = true }
        }
        .foregroundStyle(.primary).accessibilityIdentifier("chat-input")

      microphone
      Button {
        if busy { stop() } else { submit() }
      } label: {
        Group {
          if busy {
            RoundedRectangle(cornerRadius: 3).frame(width: 15, height: 15).frame(
              width: 44, height: 44)
          } else {
            icon("ArrowUp", size: 22)
          }
        }
        .foregroundStyle(Color.kitchenGreen)
        .background(Color.lime, in: Circle())
        .opacity(busy || canSend ? 1 : 0.55)
      }
      .disabled(!busy && !canSend)
      .accessibilityLabel(busy ? text("停止回复", "Stop reply") : text("发送", "Send"))
      .accessibilityIdentifier("chat-send")
    }
    .buttonStyle(.plain).foregroundStyle(Color.avocado)
    .padding(6)
    .background(
      Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 28)
    )
    .overlay(RoundedRectangle(cornerRadius: 28).stroke(Color.avocado.opacity(0.16)))
    .shadow(color: Color.kitchenGreen.opacity(0.08), radius: 8, y: 3)
  }

  private var microphone: some View {
    icon(speech.isListening ? "Waveform" : "Microphone")
      .foregroundStyle(speech.isListening ? Color.tomato : Color.avocado)
      .gesture(
        LongPressGesture(minimumDuration: 0.45).exclusively(before: TapGesture()).onEnded {
          gesture in
          switch gesture {
          case .first: beginRecording()
          case .second: dictate()
          }
        }
      )
      .accessibilityElement().accessibilityAddTraits(.isButton)
      .accessibilityLabel(
        speech.isListening ? text("结束听写", "Finish dictation") : text("听写", "Dictate")
      )
      .accessibilityHint(text("长按录制语音", "Press and hold to record a voice note"))
      .accessibilityAction { dictate() }
      .accessibilityAction(named: Text(text("录制语音", "Record voice note"))) { beginRecording() }
      .accessibilityIdentifier("chat-mic")
      .disabled(recording != nil || startingDictation)
  }

  private func submit() {
    guard canSend else { return }
    focused = false
    send(message, photos.compactMap(\.jpeg), audio, Array(items.prefix(30)))
    draft = ""
    photos = []
    clearVoice()
    notice = nil
  }

  private func openCamera() {
    Task {
      if await AVCaptureDevice.requestAccess(for: .video) {
        showCamera = true
      } else {
        notice = text("请在设置中允许使用相机。", "Allow camera access in Settings.")
      }
    }
  }

  private var photoStrip: some View {
    VStack(alignment: .leading, spacing: 4) {
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(alignment: .top, spacing: 8) {
          ForEach(photos) { photo in
            VStack(spacing: 2) {
              ZStack {
                RoundedRectangle(cornerRadius: 14).fill(Color.avocado.opacity(0.10))
                if let preview = photo.preview {
                  Image(uiImage: preview).resizable().scaledToFill()
                    .frame(width: 82, height: 64).clipShape(RoundedRectangle(cornerRadius: 14))
                }
                if photo.phase == .pending {
                  ProgressView().padding(7).background(.regularMaterial, in: Circle())
                }
              }.frame(width: 82, height: 64)
                .overlay(alignment: .topTrailing) {
                  Button {
                    photos.removeAll { $0.id == photo.id }
                  } label: {
                    icon("X", size: 15).foregroundStyle(.white)
                      .background(Circle().fill(.black.opacity(0.68)).frame(width: 26, height: 26))
                  }.accessibilityLabel(text("移除照片", "Remove photo"))
                }
              if photo.phase == .failed {
                Button(text("重试", "Retry")) { update(photo.id) { $0.phase = .pending } }
              } else if photo.phase == .review {
                Text(text("待确认", "Check")).foregroundStyle(.orange)
              }
            }.font(.caption.bold())
          }
        }
      }
      if let pendingPhoto, let index = photos.firstIndex(where: { $0.id == pendingPhoto }) {
        let position = " · \(index+1)/\(photos.count)"
        MediaActivity(
          title: (photos[index].jpeg == nil
            ? text("正在处理照片", "Preparing photo")
            : text("正在识别食材", "Identifying ingredients")) + position
        ).id(pendingPhoto)
      }
      if let review = photos.first(where: { $0.phase == .review }) {
        let names = review.ingredients.map(\.name).joined(separator: ", ")
        Button(text("请确认照片里的食材：", "Confirm these ingredients: ") + names) {
          update(review.id) { $0.phase = .ready }
        }.font(.footnote.bold()).multilineTextAlignment(.leading)
      } else if photos.contains(where: { $0.phase == .failed }) {
        Text(
          kitchen.online
            ? text("未能识别，请重试或移除照片。", "Couldn’t identify food. Retry or remove the photo.") : offline
        )
        .font(.caption)
      } else if !items.isEmpty {
        Text(items.prefix(30).map(\.name).joined(separator: ", ")).font(.caption).lineLimit(2)
        if items.count > 30 {
          Text(text("只发送前 30 种食材。", "Only the first 30 ingredients will be sent.")).font(.caption)
        }
      }
    }
  }

  private func update(_ id: UUID, _ apply: (inout ComposerPhoto) -> Void) {
    if let index = photos.firstIndex(where: { $0.id == id }) { apply(&photos[index]) }
  }

  private func recognize(_ id: UUID) async {
    guard let photo = photos.first(where: { $0.id == id }) else { return }
    do {
      var jpeg = photo.jpeg
      if jpeg == nil {
        let picked = try await photo.source?.loadTransferable(type: Data.self)
        guard let raw = picked ?? photo.cameraData else { throw CocoaError(.fileReadCorruptFile) }
        jpeg = await ComposerPhoto.compress(raw)
        try Task.checkCancellation()
        if let jpeg {
          update(id) {
            $0.jpeg = jpeg
            $0.preview = UIImage(data: jpeg)
            $0.source = nil
            $0.cameraData = nil
          }
        }
      }
      guard let jpeg, kitchen.online else { throw URLError(.cannotLoadFromNetwork) }
      let foods = try await kitchen.model.api.recognizeImage(
        data: jpeg, mimeType: "image/jpeg", filename: "ingredients.jpg",
        locale: kitchen.model.locale
      ).filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
      try Task.checkCancellation()
      update(id) {
        $0.ingredients = foods
        let uncertain = foods.contains { ($0.confidence ?? 0) < 0.7 }
        $0.phase = foods.isEmpty ? .failed : uncertain ? .review : .ready
      }
    } catch {
      if !Task.isCancelled { update(id) { $0.phase = .failed } }
    }
  }

  private func dictate() {
    guard recording == nil, !startingDictation else { return }
    player?.stop()
    player = nil
    notice = nil
    if !speech.isListening {
      do {
        try activateMicrophone()
        startingDictation = true
      } catch {
        notice = text("麦克风不可用，请稍后重试。", "Microphone unavailable. Try again later.")
        return
      }
    }
    speech.toggle(locale: Locale(identifier: kitchen.voiceLocale)) { value in
      if !value.isEmpty {
        draft = draft.isEmpty ? value : draft + " " + value
      }
    }
  }

  private var recordingControls: some View {
    HStack(spacing: 9) {
      Button(text("取消", "Cancel")) { finishRecording(save: false) }
      if recorder == nil {
        Spacer()
        ProgressView()
        Spacer()
      } else {
        HStack(spacing: 2) {
          ForEach(0..<24, id: \.self) { index in
            Capsule().fill(Color.avocado)
              .frame(maxWidth: 4).frame(height: levels.indices.contains(index) ? levels[index] : 3)
          }
        }.frame(maxWidth: .infinity).accessibilityHidden(true)
      }
      Text("\(seconds)/60 s").monospacedDigit().font(.caption)
      Button(text("完成", "Done")) { finishRecording(save: true) }.disabled(recorder == nil)
    }
    .font(.subheadline.bold()).frame(minHeight: 44).padding(.horizontal, 10)
  }

  private var audioPreview: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 10) {
        Button {
          play()
        } label: {
          HStack(spacing: 4) {
            Image(systemName: player == nil ? "play.fill" : "stop.fill")
            Text("\(seconds) s").monospacedDigit()
          }.padding(.horizontal, 12).frame(height: 36)
            .background(Color.avocado.opacity(0.09), in: Capsule())
        }
        .accessibilityLabel(
          player == nil ? text("试听", "Play recording") : text("停止试听", "Stop playback"))
        if transcription != nil {
          ProgressView()
        } else if transcriptionFailed {
          Button(text("重试", "Retry")) { transcription = UUID() }
        }
        Spacer()
        Button(text("重录", "Record again")) { beginRecording() }.disabled(speech.isListening)
        Button {
          clearVoice()
        } label: {
          icon("Trash", size: 20)
        }
        .accessibilityLabel(text("删除录音", "Delete recording"))
      }.font(.subheadline.bold())
      if let transcription {
        MediaActivity(title: text("正在转写语音…", "Transcribing voice…")).id(transcription)
      } else if transcriptionFailed {
        Text(
          kitchen.online
            ? text("没听清，请重试或重录。", "Couldn’t transcribe. Retry or record again.") : offline
        )
        .font(.caption)
      } else if transcription == nil {
        TextField(text("录音文字", "Transcript"), text: $transcript, axis: .vertical)
          .lineLimit(1...3).font(.subheadline).padding(.horizontal, 8)
      }
    }
  }

  private func beginRecording() {
    guard recording == nil, !speech.isListening, !startingDictation else { return }
    focused = false
    clearVoice()
    notice = nil
    recording = UUID()
  }

  private func activateMicrophone() throws {
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playAndRecord, options: .defaultToSpeaker)
    try session.setActive(true)
    guard session.isInputAvailable else {
      try? session.setActive(false, options: .notifyOthersOnDeactivation)
      throw CocoaError(.featureUnsupported)
    }
  }

  private func record(_ id: UUID) async {
    let allowed = await AVAudioApplication.requestRecordPermission()
    guard recording == id, !Task.isCancelled else { return }
    guard allowed else {
      recording = nil
      notice = text("请在设置中允许使用麦克风。", "Allow microphone access in Settings.")
      return
    }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(id).wav")
    do {
      try activateMicrophone()
      let input = try AVAudioRecorder(
        url: url,
        settings: [
          AVFormatIDKey: kAudioFormatLinearPCM,
          AVSampleRateKey: 16_000,
          AVNumberOfChannelsKey: 1,
          AVLinearPCMBitDepthKey: 16,
          AVLinearPCMIsFloatKey: false,
          AVLinearPCMIsBigEndianKey: false,
        ])
      input.isMeteringEnabled = true
      recorder = input
      guard input.record(forDuration: 60) else { throw CocoaError(.fileWriteUnknown) }
      while recording == id && input.isRecording {
        input.updateMeters()
        let height = CGFloat(32 * pow(10, input.averagePower(forChannel: 0) / 40))
        levels = Array((levels + [max(3, min(32, height))]).suffix(24))
        seconds = min(60, Int(input.currentTime))
        try await Task.sleep(for: .milliseconds(80))
      }
      if recording == id { finishRecording(save: true) }
    } catch {
      guard recording == id else { return }
      finishRecording(save: false)
      if !Task.isCancelled { notice = text("录音失败，请重试。", "Couldn’t record. Try again.") }
    }
  }

  private func finishRecording(save: Bool) {
    guard let id = recording else { return }
    recording = nil
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(id).wav")
    recorder?.stop()
    recorder = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    defer { try? FileManager.default.removeItem(at: url) }
    guard save else {
      seconds = 0
      levels = []
      return
    }
    guard let data = try? Data(contentsOf: url), let clip = try? AVAudioPlayer(data: data),
      clip.duration > 0
    else {
      notice = text("录音太短，请重试。", "Recording too short. Try again.")
      return
    }
    seconds = Int(ceil(clip.duration))
    audio = data
    transcription = UUID()
  }

  private func transcribe(_ id: UUID) async {
    guard let audio else { return }
    do {
      guard kitchen.online else { throw URLError(.notConnectedToInternet) }
      let words = try await kitchen.model.api.transcribe(
        data: audio, locale: kitchen.model.locale.rawValue)
      guard !Task.isCancelled, transcription == id else { return }
      transcript = words.trimmingCharacters(in: .whitespacesAndNewlines)
      transcriptionFailed = transcript.isEmpty
    } catch {
      guard !Task.isCancelled, transcription == id else { return }
      transcriptionFailed = true
    }
    transcription = nil
  }

  private func play() {
    guard let audio, !speech.isListening else { return }
    if let active = player {
      active.stop()
      player = nil
      return
    }
    guard let preview = try? AVAudioPlayer(data: audio), preview.play() else {
      notice = text("无法播放录音。", "Couldn’t play the recording.")
      return
    }
    player = preview
  }

  private func clearVoice() {
    player?.stop()
    player = nil
    audio = nil
    seconds = 0
    levels = []
    transcription = nil
    transcriptionFailed = false
    transcript = ""
  }

  private func stopMedia() {
    if speech.isListening { speech.stop() }
    player?.stop()
    player = nil
    finishRecording(save: false)
  }
}
