import CodexOpenPEHotkeyCore
import Foundation

final class ProviderAPIClient {
    @discardableResult
    func fetchModels(
        baseURL: String,
        apiKey: String,
        timeout: TimeInterval,
        completion: @escaping (Result<[String], Error>) -> Void
    ) -> URLSessionDataTask? {
        request(
            baseURL: baseURL,
            path: "models",
            apiKey: apiKey,
            timeout: timeout,
            method: "GET",
            body: nil
        ) { result in
            completion(result.flatMap { data in
                Result { try ModelListResponseParser.parse(data) }
            })
        }
    }

    @discardableResult
    func testConnection(
        baseURL: String,
        apiKey: String,
        model: String,
        timeout: TimeInterval,
        completion: @escaping (Result<String, Error>) -> Void
    ) -> URLSessionDataTask? {
        let payload: [String: Any] = [
            "model": model,
            "messages": [[
                "role": "user",
                "content": "Reply with OK only."
            ]],
            "max_tokens": 8,
            "temperature": 0
        ]
        do {
            let body = try JSONSerialization.data(withJSONObject: payload)
            return request(
                baseURL: baseURL,
                path: "chat/completions",
                apiKey: apiKey,
                timeout: timeout,
                method: "POST",
                body: body
            ) { result in
                completion(result.flatMap { data in
                    Result { try GenerationResponseParser.parse(data) }
                })
            }
        } catch {
            completion(.failure(error))
            return nil
        }
    }

    private func request(
        baseURL: String,
        path: String,
        apiKey: String,
        timeout: TimeInterval,
        method: String,
        body: Data?,
        completion: @escaping (Result<Data, Error>) -> Void
    ) -> URLSessionDataTask? {
        guard let url = URL(string: ModelProvider.normalizeBaseURL(baseURL) + "/" + path) else {
            completion(.failure(ProviderClientError.invalidURL))
            return nil
        }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if !apiKey.isEmpty { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }

        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let error { completion(.failure(error)); return }
            guard let httpResponse = response as? HTTPURLResponse, let data else {
                completion(.failure(ProviderClientError.invalidResponse))
                return
            }
            guard (200..<300).contains(httpResponse.statusCode) else {
                let message = Self.errorMessage(from: data)
                completion(.failure(ProviderClientError.httpStatus(httpResponse.statusCode, message)))
                return
            }
            completion(.success(data))
        }
        task.resume()
        return task
    }

    private static func errorMessage(from data: Data) -> String {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return String(data: data.prefix(300), encoding: .utf8) ?? ""
        }
        if let error = root["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        return ""
    }
}

enum ProviderClientError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpStatus(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid provider URL."
        case .invalidResponse: return "The provider returned an invalid response."
        case .httpStatus(let status, let message):
            return message.isEmpty ? "The provider returned HTTP \(status)." : "HTTP \(status): \(message)"
        }
    }
}
