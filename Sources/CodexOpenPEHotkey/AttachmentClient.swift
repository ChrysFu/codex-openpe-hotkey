import Foundation
import CodexOpenPEHotkeyCore

enum AttachmentClient {
    enum Failure: Error { case unavailable, invalid, tooLarge }

    static func body(_ parts: [AttachmentReader.Part], original: String, detail: PromptDetail, model: String) throws -> Data {
        var files: [AttachmentDocument] = []
        var images: [[String: Any]] = []
        for part in parts {
            switch part {
            case .text(let file): files.append(file)
            case .image(let name, let uri):
                images.append(["type":"text","text":"图片：\(name)"])
                images.append(["type":"image_url","image_url":["url": uri]])
            }
        }
        let prompt = PromptContext(files: files).request(original, detail: detail, decision: .include)
        let content: Any
        if images.isEmpty { content = prompt }
        else { content = [["type":"text", "text":prompt]] + images }
        let messages: [[String:Any]] = [
            ["role":"system","content":PromptDetail.systemInstruction],
            ["role":"user","content":content]
        ]
        return try JSONSerialization.data(withJSONObject:["model": model, "messages": messages])
    }

    // The local OpenPE endpoint only accepts plain prompt strings. Use the same
    // configured provider and credential as the app's connection test for files.
    static func send(_ parts: [AttachmentReader.Part], original: String, detail: PromptDetail,
                     completion: @escaping (Result<String, Error>) -> Void) throws -> URLSessionDataTask {
        let settings = ReleaseInstaller.currentRuntimeConfiguration
        let provider = ModelProvider.detect(baseURL: settings.baseURL)
        guard let url = URL(string: ModelProvider.normalizeBaseURL(settings.baseURL) + "/chat/completions"),
              url.scheme == "https" || ["localhost","127.0.0.1","[::1]"].contains(url.host ?? "") else { throw Failure.unavailable }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: TimeInterval(settings.timeoutSeconds))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if provider.requiresAPIKey {
            guard let key = ReleaseInstaller.storedAPIKeyWithoutUserInteraction(provider: provider, baseURL: settings.baseURL) else { throw Failure.unavailable }
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try body(parts, original: original, detail: detail, model: settings.model)
        let network = URLSession(configuration: .ephemeral, delegate: SameEndpoint(), delegateQueue: nil)
        let task = network.dataTask(with: request) { data, response, error in
            defer { network.finishTasksAndInvalidate() }
            completion(Result {
                if let error { throw error }
                guard let http = response as? HTTPURLResponse, let data else { throw Failure.invalid }
                guard (200..<300).contains(http.statusCode) else {
                    throw OpenPEClientError.httpError(statusCode: http.statusCode, requestID: nil)
                }
                if let root = try JSONSerialization.jsonObject(with: data) as? [String:Any],
                   let first = (root["choices"] as? [[String:Any]])?.first,
                   first["finish_reason"] as? String == "length" { throw Failure.tooLarge }
                return try GenerationResponseParser.parse(data)
            })
        }
        task.resume()
        return task
    }

    private final class SameEndpoint: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}
