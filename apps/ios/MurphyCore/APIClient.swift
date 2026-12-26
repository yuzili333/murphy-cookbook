import Foundation

public struct APIError: LocalizedError, Sendable {
  public let status: Int
  public let code: String?
  public let message: String

  public var errorDescription: String? { message }
}

private struct APIEnvelope<Value: Decodable>: Decodable {
  let data: Value
}

private struct APIErrorEnvelope: Decodable {
  struct Payload: Decodable {
    let code: String?
    let message: String?
  }
  let error: Payload?
}

private struct IngredientsEnvelope: Decodable {
  let ingredients: [Ingredient]
}

private struct SuggestionsEnvelope: Decodable {
  let suggestions: [SeasonalSuggestion]
}

private struct VideoEnvelope: Decodable {
  let video: CookingVideo?
}

private struct ProfilePayload: Encodable {
  let id = "chat_context_profile"
  let nickname: String
  let age: Int
  let tastePreferences: [String]
  let allergens: [String]
  let dietaryHabits: [String]
}

private struct RecommendationPayload: Encodable {
  let profileId = "chat_context_profile"
  let profile: ProfilePayload
  let ingredients: [Ingredient]
  let userPrompt: String
  let locale: String
  let pinyinMode: Bool
  let sortBy = "balanced"
  let allowExtraIngredients = false
}

private struct DetailPayload: Encodable {
  struct RecipePayload: Encodable {
    let id: String
    let name: String
    let namePinyin: String?
    let englishName: String?
    let ageRange: String?
    let difficulty: String?
    let estimatedTimeMinutes: Int?
    let fitReasons: [String]?
    let riskAlerts: [String]?
    let nutritionSummary: String?
    let ingredients: [RecipeIngredient]?
    let extraIngredients: [String]?
    let canCookWithCurrentIngredients: Bool?
  }

  let profileId = "chat_context_profile"
  let profile: ProfilePayload
  let ingredients: [Ingredient]
  let recipe: RecipePayload
  let locale: String
  let pinyinMode: Bool
}

public struct SSEParser: Sendable {
  private var buffer = Data()

  public init() {}

  public mutating func append(_ data: Data) throws -> [StreamEvent] {
    buffer.append(data)
    var events: [StreamEvent] = []
    let delimiter = Data("\n\n".utf8)

    while let range = buffer.range(of: delimiter) {
      let packet = buffer[..<range.lowerBound]
      buffer.removeSubrange(..<range.upperBound)
      if let event = try decodePacket(Data(packet)) {
        events.append(event)
      }
    }
    return events
  }

  public mutating func finish() throws -> [StreamEvent] {
    guard !buffer.isEmpty else { return [] }
    defer { buffer.removeAll(keepingCapacity: false) }
    return try decodePacket(buffer).map { [$0] } ?? []
  }

  private func decodePacket(_ data: Data) throws -> StreamEvent? {
    guard let packet = String(data: data, encoding: .utf8) else { return nil }
    let payload =
      packet
      .split(separator: "\n", omittingEmptySubsequences: false)
      .filter { $0.hasPrefix("data:") }
      .map { line in
        let value = line.dropFirst(5)
        return value.first == " " ? String(value.dropFirst()) : String(value)
      }
      .joined(separator: "\n")
    guard !payload.isEmpty else { return nil }
    return try JSONDecoder().decode(StreamEvent.self, from: Data(payload.utf8))
  }
}

public actor APIClient {
  public static let recommendationTimeout: TimeInterval = 120
  public static let detailTimeout: TimeInterval = 105
  public static let maximumUploadBytes = 10 * 1_024 * 1_024

  private let baseURL: URL
  private let session: URLSession
  private let encoder: JSONEncoder
  private let decoder: JSONDecoder

  public init(baseURL: URL, session: URLSession = .shared) {
    self.baseURL = baseURL
    self.session = session
    self.encoder = JSONEncoder()
    self.decoder = JSONDecoder()
  }

  public static func configured(bundle: Bundle = .main) -> APIClient {
    #if DEBUG
      if let endpoint = UserDefaults.standard.string(forKey: "murphy.testEndpoint"),
        let url = URL(string: endpoint), url.scheme == "https" || url.host == "127.0.0.1"
      {
        return APIClient(baseURL: url)
      }
    #endif
    let configured = bundle.object(forInfoDictionaryKey: "API_BASE_URL") as? String
    let url = URL(string: configured ?? "http://127.0.0.1:3001/api/v1")!
    return APIClient(baseURL: url)
  }

  public func speech(text: String, locale: AppLocale) async throws -> Data {
    var request = request(path: "chat/speech", timeout: 12)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try encoder.encode(["text": text, "locale": locale.rawValue])
    let (data, response) = try await session.data(for: request)
    guard let http = response as? HTTPURLResponse, http.statusCode == 200,
      http.mimeType == "audio/mpeg", !data.isEmpty
    else { throw URLError(.badServerResponse) }
    return data
  }

  public func parseIngredients(text: String, locale: AppLocale = .zh, voice: Bool = false)
    async throws -> [Ingredient]
  {
    struct Payload: Encodable {
      let text: String?
      let transcript: String?
      let locale: String
    }
    let result: IngredientsEnvelope = try await post(
      voice ? "ingredients/parse-voice" : "ingredients/parse-text",
      payload: Payload(
        text: voice ? nil : text, transcript: voice ? text : nil, locale: locale.rawValue))
    return result.ingredients
  }

  public func seasonalSuggestions(month: Int, childContext: String) async throws
    -> [SeasonalSuggestion]
  {
    struct Payload: Encodable {
      let month: Int
      let childContext: String
    }
    let result: SuggestionsEnvelope = try await post(
      "ingredients/seasonal-suggestions",
      payload: Payload(month: month, childContext: String(childContext.prefix(120)))
    )
    return result.suggestions
  }

  public func ingredientKnowledge(name: String, locale: AppLocale, pinyinMode: Bool) async throws
    -> IngredientKnowledge
  {
    struct Payload: Encodable {
      let name: String
      let locale: String
      let pinyinMode: Bool
    }
    return try await post(
      "ingredients/knowledge",
      payload: Payload(
        name: String(name.prefix(30)), locale: locale.rawValue, pinyinMode: pinyinMode)
    )
  }

  public func recognizeImage(
    data: Data, mimeType: String, filename: String, locale: AppLocale = .zh
  ) async throws
    -> [Ingredient]
  {
    guard data.count <= Self.maximumUploadBytes else {
      throw APIError(status: 0, code: "IMAGE_TOO_LARGE", message: "图片不能超过 10 MB。")
    }
    let boundary = "MurphyBoundary-\(UUID().uuidString)"
    var body = Data()
    body.append(
      Data(
        "--\(boundary)\r\nContent-Disposition: form-data; name=\"locale\"\r\n\r\n\(locale.rawValue)\r\n"
          .utf8))
    body.append(Data("--\(boundary)\r\n".utf8))
    body.append(
      Data("Content-Disposition: form-data; name=\"image\"; filename=\"\(filename)\"\r\n".utf8))
    body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
    body.append(data)
    body.append(Data("\r\n--\(boundary)--\r\n".utf8))

    var request = request(path: "ingredients/recognize-image", timeout: Self.detailTimeout)
    request.httpMethod = "POST"
    request.setValue(
      "multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
    request.httpBody = body
    let result: IngredientsEnvelope = try await execute(request)
    return result.ingredients
  }

  public func transcribe(data: Data, locale: String) async throws -> String {
    struct Transcript: Decodable { let text: String }
    let boundary = "Murphy-\(UUID().uuidString)"
    var body = Data(
      "--\(boundary)\r\nContent-Disposition: form-data; name=\"locale\"\r\n\r\n\(locale)\r\n".utf8)
    body.append(
      Data(
        "--\(boundary)\r\nContent-Disposition: form-data; name=\"audio\"; filename=\"voice.wav\"\r\nContent-Type: audio/wav\r\n\r\n"
          .utf8))
    body.append(data)
    body.append(Data("\r\n--\(boundary)--\r\n".utf8))
    var req = request(path: "chat/transcribe", timeout: Self.detailTimeout)
    req.httpMethod = "POST"
    req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
    req.httpBody = body
    let value: Transcript = try await execute(req)
    return value.text
  }

  public func chat(
    message: String, history: [[String: String]], recipes: [RecipeSummary],
    ingredients: [Ingredient], favorites: [String], memory: [String], allergens: [String],
    locale: AppLocale
  ) throws -> AsyncThrowingStream<StreamEvent, Error> {
    struct Dish: Encodable {
      let name: String
      let ingredients: [RecipeIngredient]
      let servings: Int?
    }
    struct Payload: Encodable {
      let catalogVersion = "phone-v1"
      let supportsServingCards = true
      let message: String
      let history: [[String: String]]
      let recipes: [Dish]
      let ingredients: [Ingredient]
      let favorites, memory, allergens: [String]
      let locale: String
    }
    let payload = Payload(
      message: message, history: history,
      recipes: recipes.map {
        Dish(name: $0.name, ingredients: $0.ingredients ?? [], servings: $0.servings ?? 2)
      }, ingredients: ingredients, favorites: favorites, memory: memory, allergens: allergens,
      locale: locale.rawValue)
    return try stream(path: "chat/stream", payload: payload, timeout: 110)
  }

  public func recommendationStream(
    ingredients: [Ingredient],
    userPrompt: String,
    childContext: String,
    locale: AppLocale,
    pinyinMode: Bool, allergens: [String] = []
  ) throws -> AsyncThrowingStream<StreamEvent, Error> {
    let profile = profilePayload(childContext: childContext, locale: locale, allergens: allergens)
    let payload = RecommendationPayload(
      profile: profile,
      ingredients: ingredients,
      userPrompt: userPrompt,
      locale: locale.rawValue,
      pinyinMode: pinyinMode
    )
    return try stream(
      path: "recommendations/recipes/stream", payload: payload, timeout: Self.recommendationTimeout)
  }

  public func detailStream(
    recipe: RecipeSummary,
    ingredients: [Ingredient],
    childContext: String,
    locale: AppLocale,
    pinyinMode: Bool, allergens: [String] = []
  ) throws -> AsyncThrowingStream<StreamEvent, Error> {
    let payload = DetailPayload(
      profile: profilePayload(childContext: childContext, locale: locale, allergens: allergens),
      ingredients: ingredients,
      recipe: .init(
        id: recipe.id,
        name: recipe.name,
        namePinyin: recipe.namePinyin,
        englishName: recipe.englishName,
        ageRange: recipe.ageRange,
        difficulty: recipe.difficulty,
        estimatedTimeMinutes: recipe.estimatedTimeMinutes,
        fitReasons: recipe.fitReasons,
        riskAlerts: recipe.riskAlerts,
        nutritionSummary: recipe.nutritionSummary,
        ingredients: recipe.ingredients,
        extraIngredients: recipe.extraIngredients,
        canCookWithCurrentIngredients: recipe.canCookWithCurrentIngredients
      ),
      locale: locale.rawValue,
      pinyinMode: pinyinMode
    )
    return try stream(path: "recipes/detail/stream", payload: payload, timeout: Self.detailTimeout)
  }

  public func ask(
    recipe: RecipeSummary, step: CookingStep, history: [[String: String]], question: String,
    allergens: [String], locale: AppLocale
  ) throws -> AsyncThrowingStream<StreamEvent, Error> {
    struct Payload: Encodable {
      let recipe, step, question, locale: String
      let history: [[String: String]]
      let ingredients, allergens: [String]
    }
    return try stream(
      path: "cooking/ask/stream",
      payload: Payload(
        recipe: recipe.name,
        step: String(
          (step.title + " " + step.description + " " + (step.parentAction ?? "")).prefix(600)),
        question: question, locale: locale.rawValue, history: Array(history.suffix(8)),
        ingredients: recipe.ingredients?.map { $0.name } ?? [], allergens: allergens),
      timeout: Self.detailTimeout)
  }

  public func feedback(recipe: RecipeSummary, liked: Bool, locale: AppLocale) async throws -> String
  {
    struct Feedback: Decodable { let praise, improvement, nextSuggestion: String }
    struct Payload: Encodable {
      let recipe: [String: String]
      let tasteFeedback, locale: String
    }
    let result: Feedback = try await post(
      "cooking-feedback",
      payload: Payload(
        recipe: ["name": recipe.name], tasteFeedback: liked ? "liked" : "disliked",
        locale: locale.rawValue))
    return [result.praise, result.improvement, result.nextSuggestion].joined(separator: " ")
  }

  public func matchVideo(recipeName: String) async throws -> CookingVideo? {
    struct Payload: Encodable { let recipeName: String }
    let result: VideoEnvelope = try await post(
      "recipe-videos/match", payload: Payload(recipeName: recipeName))
    return result.video
  }

  private func profilePayload(childContext: String, locale: AppLocale, allergens: [String])
    -> ProfilePayload
  {
    let defaultRules =
      locale == .zh
      ? ["低油脂", "轻口味", "膳食均衡", "维生素丰富"]
      : ["low oil", "mild flavor", "balanced meals", "vitamin rich"]
    return ProfilePayload(
      nickname: locale == .zh ? "小学阶段学生" : "Student",
      age: 8,
      tastePreferences: childContext.isEmpty ? defaultRules : [childContext],
      allergens: allergens,
      dietaryHabits: childContext.isEmpty ? defaultRules : [childContext]
    )
  }

  private func post<Payload: Encodable, Value: Decodable>(
    _ path: String,
    payload: Payload,
    timeout: TimeInterval = APIClient.detailTimeout
  ) async throws -> Value {
    var request = request(path: path, timeout: timeout)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try encoder.encode(payload)
    return try await execute(request)
  }

  private static let deviceID: String = {
    let defaults = UserDefaults.standard
    if let id = defaults.string(forKey: "murphy.installID") { return id }
    let id = UUID().uuidString
    defaults.set(id, forKey: "murphy.installID")
    return id
  }()

  private func request(path: String, timeout: TimeInterval) -> URLRequest {
    var request = URLRequest(url: baseURL.appendingPathComponent(path))
    request.setValue(Self.deviceID, forHTTPHeaderField: "X-Murphy-Device")
    request.timeoutInterval = timeout
    request.cachePolicy = .reloadIgnoringLocalCacheData
    return request
  }

  private func execute<Value: Decodable>(_ request: URLRequest) async throws -> Value {
    do {
      let (data, response) = try await session.data(for: request)
      guard let http = response as? HTTPURLResponse else {
        throw APIError(status: 0, code: nil, message: "服务器响应无效。")
      }
      guard (200..<300).contains(http.statusCode) else {
        throw decodeError(data: data, status: http.statusCode)
      }
      return try decoder.decode(APIEnvelope<Value>.self, from: data).data
    } catch let error as APIError {
      throw error
    } catch let error as URLError {
      throw Self.transportError(error)
    }
  }

  private func stream<Payload: Encodable>(
    path: String,
    payload: Payload,
    timeout: TimeInterval
  ) throws -> AsyncThrowingStream<StreamEvent, Error> {
    var configuredRequest = request(path: path, timeout: timeout)
    configuredRequest.httpMethod = "POST"
    configuredRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
    configuredRequest.setValue("text/event-stream", forHTTPHeaderField: "Accept")
    configuredRequest.httpBody = try encoder.encode(payload)
    let request = configuredRequest
    let session = session

    return AsyncThrowingStream { continuation in
      let task = Task {
        do {
          let (bytes, response) = try await session.bytes(for: request)
          guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
          else {
            throw APIError(
              status: (response as? HTTPURLResponse)?.statusCode ?? 0,
              code: nil,
              message: "流式请求失败。"
            )
          }
          var parser = SSEParser()
          var finished = false
          for try await byte in bytes {
            try Task.checkCancellation()
            for event in try parser.append(Data([byte])) {
              if event.type == "finish" || event.cardType == "recipe-detail" { finished = true }
              continuation.yield(event)
            }
          }
          for event in try parser.finish() {
            if event.type == "finish" || event.cardType == "recipe-detail" { finished = true }
            continuation.yield(event)
          }
          if !finished { throw URLError(.networkConnectionLost) }
          continuation.finish()
        } catch is CancellationError {
          continuation.finish()
        } catch let error as URLError {
          if path == "chat/stream" {
            continuation.finish(throwing: error)
          } else {
            continuation.finish(throwing: Self.transportError(error))
          }
        } catch {
          continuation.finish(throwing: error)
        }
      }
      continuation.onTermination = { _ in task.cancel() }
    }
  }

  private func decodeError(data: Data, status: Int) -> APIError {
    let payload = try? decoder.decode(APIErrorEnvelope.self, from: data)
    return APIError(
      status: status,
      code: payload?.error?.code,
      message: payload?.error?.message ?? "请求失败，请稍后重试。"
    )
  }

  private nonisolated static func transportError(_ error: URLError) -> APIError {
    let message: String
    switch error.code {
    case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed, .networkConnectionLost,
      .notConnectedToInternet, .timedOut:
      message = "无法连接智能体服务，请检查网络或 API 服务后重试。"
    case .cancelled:
      message = "请求已取消。"
    default:
      message = "智能体服务连接异常，请稍后重试。"
    }
    return APIError(status: 0, code: "NETWORK_UNAVAILABLE", message: message)
  }
}
