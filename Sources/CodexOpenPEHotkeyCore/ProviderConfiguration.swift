import Foundation

public enum ModelProvider: String, CaseIterable, Codable, Identifiable, Sendable {
    case openAI
    case openRouter
    case deepSeek
    case kimi
    case siliconFlow
    case ollama
    case lmStudio
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .openAI: return "OpenAI"
        case .openRouter: return "OpenRouter"
        case .deepSeek: return "DeepSeek"
        case .kimi: return "Kimi"
        case .siliconFlow: return "SiliconFlow"
        case .ollama: return "Ollama"
        case .lmStudio: return "LM Studio"
        case .custom: return "Custom"
        }
    }

    public var defaultBaseURL: String {
        switch self {
        case .openAI: return "https://api.openai.com/v1"
        case .openRouter: return "https://openrouter.ai/api/v1"
        case .deepSeek: return "https://api.deepseek.com/v1"
        case .kimi: return "https://api.moonshot.cn/v1"
        case .siliconFlow: return "https://api.siliconflow.cn/v1"
        case .ollama: return "http://127.0.0.1:11434/v1"
        case .lmStudio: return "http://127.0.0.1:1234/v1"
        case .custom: return ""
        }
    }

    public var defaultModel: String {
        switch self {
        case .openAI: return "gpt-5.4-mini"
        case .openRouter: return "openai/gpt-5.4-mini"
        case .deepSeek: return "deepseek-chat"
        case .kimi: return "moonshot-v1-8k"
        case .siliconFlow: return "Qwen/Qwen3-8B"
        case .ollama: return "qwen3:8b"
        case .lmStudio, .custom: return ""
        }
    }

    public var requiresAPIKey: Bool {
        self != .ollama && self != .lmStudio
    }

    public static func detect(baseURL: String) -> ModelProvider {
        let normalized = normalizeBaseURL(baseURL).lowercased()
        return allCases.first { provider in
            provider != .custom && normalizeBaseURL(provider.defaultBaseURL).lowercased() == normalized
        } ?? .custom
    }

    public static func normalizeBaseURL(_ value: String) -> String {
        var normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
        while normalized.hasSuffix("/") { normalized.removeLast() }
        return normalized
    }
}

public struct ProviderConfiguration: Equatable, Sendable {
    public let provider: ModelProvider
    public let baseURL: String
    public let model: String
    public let apiKey: String
    public let outputLanguage: String
    public let progressLanguage: String
    public let timeoutSeconds: Int
    public let hotKey: String

    public init(
        provider: ModelProvider,
        baseURL: String,
        model: String,
        apiKey: String,
        outputLanguage: String,
        progressLanguage: String,
        timeoutSeconds: Int,
        hotKey: String
    ) throws {
        let normalizedBaseURL = ModelProvider.normalizeBaseURL(baseURL)
        guard let url = URL(string: normalizedBaseURL),
              url.scheme == "http" || url.scheme == "https",
              url.host != nil else {
            throw ProviderConfigurationError.invalidBaseURL
        }
        let normalizedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedModel.isEmpty else { throw ProviderConfigurationError.modelRequired }
        let normalizedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !provider.requiresAPIKey || !normalizedKey.isEmpty else {
            throw ProviderConfigurationError.apiKeyRequired
        }
        guard (5...600).contains(timeoutSeconds) else {
            throw ProviderConfigurationError.invalidTimeout
        }
        _ = try HotKeyShortcut(hotKey)

        self.provider = provider
        self.baseURL = normalizedBaseURL
        self.model = normalizedModel
        self.apiKey = normalizedKey
        self.outputLanguage = outputLanguage
        self.progressLanguage = progressLanguage
        self.timeoutSeconds = timeoutSeconds
        self.hotKey = try HotKeyShortcut(hotKey).displayName
    }
}

public enum ProviderConfigurationError: LocalizedError, Equatable {
    case invalidBaseURL
    case modelRequired
    case apiKeyRequired
    case invalidTimeout

    public var errorDescription: String? {
        switch self {
        case .invalidBaseURL: return "The API base URL must be an absolute HTTP or HTTPS URL."
        case .modelRequired: return "A model is required."
        case .apiKeyRequired: return "An API key is required for this provider."
        case .invalidTimeout: return "The timeout must be between 5 and 600 seconds."
        }
    }
}

public struct OpenPEEnvironmentDocument: Equatable, Sendable {
    public let values: [String: String]

    public init(values: [String: String]) {
        self.values = values
    }

    public init(serialized: String) {
        var result: [String: String] = [:]
        for line in serialized.split(whereSeparator: \Character.isNewline) {
            let text = String(line).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, !text.hasPrefix("#"), let separator = text.firstIndex(of: "=") else {
                continue
            }
            let key = String(text[..<separator]).trimmingCharacters(in: .whitespaces)
            var value = String(text[text.index(after: separator)...])
                .trimmingCharacters(in: .whitespaces)
            if value.count >= 2, value.first == "\"", value.last == "\"" {
                value.removeFirst()
                value.removeLast()
                value = value
                    .replacingOccurrences(of: "\\\"", with: "\"")
                    .replacingOccurrences(of: "\\\\", with: "\\")
            }
            if !key.isEmpty { result[key] = value }
        }
        values = result
    }

    public func serialized() -> String {
        values.keys.sorted().map { key in
            let value = values[key] ?? ""
            let escaped = value
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
            return "\(key)=\"\(escaped)\""
        }.joined(separator: "\n") + "\n"
    }
}

public enum ModelListResponseParser {
    public static func parse(_ data: Data) throws -> [String] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = root["data"] as? [[String: Any]] else {
            throw ProviderResponseError.invalidModelsResponse
        }
        var seen = Set<String>()
        return entries.compactMap { entry in
            guard let id = entry["id"] as? String, !id.isEmpty, seen.insert(id).inserted else {
                return nil
            }
            return id
        }
    }
}

public enum GenerationResponseParser {
    public static func parse(_ data: Data) throws -> String {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let first = choices.first,
              let message = first["message"] as? [String: Any],
              let content = message["content"] as? String,
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ProviderResponseError.invalidGenerationResponse
        }
        return content
    }
}

public enum ProviderResponseError: LocalizedError, Equatable {
    case invalidModelsResponse
    case invalidGenerationResponse

    public var errorDescription: String? {
        switch self {
        case .invalidModelsResponse: return "The provider returned an invalid model list."
        case .invalidGenerationResponse: return "The provider returned an invalid generation response."
        }
    }
}
