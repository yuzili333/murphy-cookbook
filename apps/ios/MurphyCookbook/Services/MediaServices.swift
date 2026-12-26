@preconcurrency import AVFoundation
import Observation
@preconcurrency import Speech
import SwiftUI
import UIKit

@MainActor
@Observable
final class SpeechRecognizerService {
  var isListening = false
  var transcript = ""
  var errorMessage: String?

  private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
  private let engine = AVAudioEngine()
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?

  func toggle(locale: Locale, onFinal: @escaping (String) -> Void) {
    if isListening {
      stop()
      if !transcript.isEmpty { onFinal(transcript) }
      return
    }
    Task { await start(locale: locale, onFinal: onFinal) }
  }

  func stop() {
    engine.stop()
    engine.inputNode.removeTap(onBus: 0)
    request?.endAudio()
    task?.cancel()
    request = nil
    task = nil
    isListening = false
  }

  private func start(locale: Locale, onFinal: @escaping (String) -> Void) async {
    let speechStatus = await withCheckedContinuation { continuation in
      SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
    }
    guard speechStatus == .authorized else {
      errorMessage = "Speech recognition permission is required."
      return
    }
    let microphone = await withCheckedContinuation { continuation in
      AVAudioApplication.requestRecordPermission { allowed in
        continuation.resume(returning: allowed)
      }
    }
    guard microphone else {
      errorMessage = "Microphone permission is required."
      return
    }

    transcript = ""
    let request = SFSpeechAudioBufferRecognitionRequest()
    request.shouldReportPartialResults = true
    self.request = request
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    input.installTap(onBus: 0, bufferSize: 1_024, format: format) { buffer, _ in
      request.append(buffer)
    }
    engine.prepare()
    do {
      try engine.start()
      isListening = true
      let activeRecognizer = SFSpeechRecognizer(locale: locale) ?? recognizer
      task = activeRecognizer?.recognitionTask(with: request) { [weak self] result, error in
        Task { @MainActor in
          guard let self else { return }
          if let result {
            self.transcript = result.bestTranscription.formattedString
            if result.isFinal {
              let final = self.transcript
              self.stop()
              onFinal(final)
            }
          }
          if error != nil { self.stop() }
        }
      }
    } catch {
      errorMessage = error.localizedDescription
      stop()
    }
  }
}

@MainActor
final class SpeechPlaybackService {
  private let synthesizer = AVSpeechSynthesizer()

  func speak(_ text: String, locale: String) {
    if synthesizer.isSpeaking {
      synthesizer.stopSpeaking(at: .immediate)
      return
    }
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = AVSpeechSynthesisVoice(language: locale)
    utterance.rate = 0.46
    synthesizer.speak(utterance)
  }
}

extension UIImage {
  var ingredientJPEG: Data? {
    let limit = CGSize(width: 1280, height: 1280)
    if max(size.width, size.height) * scale > limit.width {
      return preparingThumbnail(of: limit)?.jpegData(compressionQuality: 0.84)
    }
    return jpegData(compressionQuality: 0.84)
  }
}

struct CameraPicker: UIViewControllerRepresentable {
  let onImage: (Data) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

  func makeUIViewController(context: Context) -> UIImagePickerController {
    let picker = UIImagePickerController()
    picker.delegate = context.coordinator
    picker.sourceType =
      UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
    if picker.sourceType == .camera { picker.cameraCaptureMode = .photo }
    return picker
  }

  func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

  final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate
  {
    let parent: CameraPicker
    init(parent: CameraPicker) { self.parent = parent }

    func imagePickerController(
      _ picker: UIImagePickerController,
      didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
      if let image = info[.originalImage] as? UIImage,
        let data = image.ingredientJPEG
      {
        parent.onImage(data)
      }
      picker.dismiss(animated: true)
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
      picker.dismiss(animated: true)
    }
  }
}
