import Foundation
import CodexOpenPEHotkeyCore

// Main-thread state machine: only one request in flight, including the final rewrite.
final class AttachmentAnalysis {
    typealias Part = AttachmentReader.Part
    private var task: URLSessionDataTask?
    private var cancelled = false
    private var requests = 0
    private var summaries = [String]()
    private let original: String
    private let detail: PromptDetail
    private let progress: (String) -> Bool
    private let finish: (Result<String, Error>) -> Void

    init(original: String, detail: PromptDetail, progress: @escaping (String) -> Bool,
         finish: @escaping (Result<String, Error>) -> Void) {
        self.original = original
        self.detail = detail
        self.progress = progress
        self.finish = finish
    }

    func cancel() {
        cancelled = true
        task?.cancel()
    }

    func start(_ parts: [Part]) {
        var files = [AttachmentDocument]()
        var images = [Part]()
        for part in parts {
            if case .text(let document) = part { files.append(document) }
            else { images.append(part) }
        }
        let length = files.reduce(0) { $0 + $1.text.utf8.count }
        guard length > AttachmentBatch.bytes else {
            request(parts, label: requests == 0 ? "已加载 \(parts.count) 个附件" : "正在汇总优化")
            return
        }
        guard length <= 128 * AttachmentBatch.bytes else {
            finish(.failure(AttachmentClient.Failure.tooManyBatches)); return
        }
        let chunks = AttachmentBatch.split(PromptContext(files: files).attachmentText)
        guard chunks.count + requests <= 128 else {
            finish(.failure(AttachmentClient.Failure.tooManyBatches)); return
        }
        summaries = []
        analyze(chunks, images, index: 0)
    }

    private func analyze(_ chunks: [String], _ images: [Part], index: Int) {
        if index == chunks.count {
            let notes = summaries.joined(separator: "\n")
            guard notes.utf8.count < chunks.reduce(0, { $0 + $1.utf8.count }) else {
                finish(.failure(AttachmentClient.Failure.tooLarge)); return
            }
            start([.text(AttachmentDocument(name: "分批提取的资料要点", text: notes))] + images)
            return
        }
        let label = "正在分析附件 \(index + 1)/\(chunks.count)"
        request([.text(AttachmentDocument(name: label, text: chunks[index]))], label: label) { [weak self] note in
            self?.summaries.append(note)
            self?.analyze(chunks, images, index: index + 1)
        }
    }

    private func request(_ parts: [Part], label: String, next: ((String) -> Void)? = nil) {
        guard !cancelled, progress(label) else { return }
        requests += 1
        do {
            task = try AttachmentClient.send(parts, original: original, detail: detail, analyzing: next != nil) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self, !self.cancelled else { return }
                    if case .success(let value) = result, let next { next(value) }
                    else { self.finish(result) }
                }
            }
        } catch { finish(.failure(error)) }
    }
}
