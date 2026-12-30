import CoreGraphics
import CodexOpenPEHotkeyCore
import Darwin
import Foundation

private var failures = 0

private func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    if condition() {
        print("PASS: \(message)")
    } else {
        failures += 1
        print("FAIL: \(message)")
    }
}

expect(ModelProvider.allCases.count == 8, "All supported model providers are exposed")
expect(
    ModelProvider.openAI.defaultBaseURL == "https://api.openai.com/v1",
    "OpenAI uses the official API base URL"
)
expect(!ModelProvider.ollama.requiresAPIKey, "Ollama does not require a user API key")
expect(!ModelProvider.lmStudio.requiresAPIKey, "LM Studio does not require a user API key")
expect(
    ModelProvider.detect(baseURL: "http://127.0.0.1:11434/v1") == .ollama,
    "Provider is detected from an existing Ollama configuration"
)

do {
    let configuration = try ProviderConfiguration(
        provider: .openAI,
        baseURL: "https://api.openai.com/v1/",
        model: "gpt-5.4-mini",
        apiKey: "secret",
        outputLanguage: "zh",
        progressLanguage: "zh",
        timeoutSeconds: 75,
        hotKey: "Option+Q"
    )
    expect(configuration.baseURL == "https://api.openai.com/v1", "Trailing base URL slash is normalized")
} catch {
    failures += 1
    print("FAIL: Valid provider configuration threw \(error)")
}

do {
    _ = try ProviderConfiguration(
        provider: .openAI,
        baseURL: "https://api.openai.com/v1",
        model: "gpt-5.4-mini",
        apiKey: "",
        outputLanguage: "zh",
        progressLanguage: "zh",
        timeoutSeconds: 75,
        hotKey: "Option+Q"
    )
    failures += 1
    print("FAIL: Remote provider accepted an empty API key")
} catch ProviderConfigurationError.apiKeyRequired {
    print("PASS: Remote provider requires an API key")
} catch {
    failures += 1
    print("FAIL: Empty API key returned the wrong error: \(error)")
}

do {
    let local = try ProviderConfiguration(
        provider: .ollama,
        baseURL: "http://127.0.0.1:11434/v1",
        model: "qwen3:8b",
        apiKey: "",
        outputLanguage: "en",
        progressLanguage: "en",
        timeoutSeconds: 120,
        hotKey: "Command+Shift+P"
    )
    expect(local.apiKey.isEmpty, "Local providers accept an empty API key")
} catch {
    failures += 1
    print("FAIL: Local provider configuration threw \(error)")
}

let environmentDocument = OpenPEEnvironmentDocument(values: [
    "OPENPE_BASE_URL": "https://api.deepseek.com/v1",
    "OPENPE_MODEL": "deepseek-chat",
    "OPENPE_LANGUAGE": "zh",
    "OPENPE_TIMEOUT": "90s",
    "OPENPE_SYSTEM_PROMPT": "Rewrite \"carefully\" and preserve intent."
])
let serializedEnvironment = environmentDocument.serialized()
let parsedEnvironment = OpenPEEnvironmentDocument(serialized: serializedEnvironment)
expect(
    parsedEnvironment.values == environmentDocument.values,
    "OpenPE environment configuration round-trips quoted values"
)

do {
    let models = try ModelListResponseParser.parse(Data("""
    {"data":[{"id":"gpt-4.1"},{"id":"gpt-5"},{"id":"gpt-4.1"}]}
    """.utf8))
    expect(models == ["gpt-4.1", "gpt-5"], "Model discovery parses, deduplicates, and preserves order")
} catch {
    failures += 1
    print("FAIL: Model discovery response parsing threw \(error)")
}

do {
    let result = try GenerationResponseParser.parse(Data("""
    {"choices":[{"message":{"content":"Connection successful"}}]}
    """.utf8))
    expect(result == "Connection successful", "Connection test parses generated message content")
} catch {
    failures += 1
    print("FAIL: Generation response parsing threw \(error)")
}

expect(AttachmentReference.parse("移除附件“研究 报告.pdf”")?.name == "研究 报告.pdf",
       "Keep the actual filename in a quoted attachment button")
let localPDF = URL(fileURLWithPath: "/tmp/研究 报告.pdf")
let pdfName = localPDF.lastPathComponent
let paths = [localPDF.absoluteString, localPDF.path, "https://example.org/file.pdf", "file://other/研究%20报告.pdf"]
expect(AttachmentReference.resolve(pdfName, paths: paths).url == localPDF, "Read local AX paths in URL and filename formats")
expect(AttachmentReference.resolve(pdfName, paths: paths + ["/else/研究 报告.pdf"]).url == nil, "Reject competing local paths")
expect(AttachmentReference.resolve(pdfName, paths: [pdfName, "file://other/tmp/研究%20报告.pdf", "/tmp/报告.pdf"]).url == nil,
       "Ignore bare names, remote hosts and partial matches")
let pendingPDF = AttachmentReference(name: pdfName, url: nil)
let resolvedPDF = AttachmentReference(name: pdfName, url: localPDF)
expect(AttachmentReference.canRefresh([pendingPDF], with: [resolvedPDF]), "Accept delayed paths")
expect(!AttachmentReference.canRefresh([resolvedPDF], with: [pendingPDF]), "Cancel if a path disappears")
expect(!AttachmentReference.canRefresh([resolvedPDF], with: [.init(name: pdfName, url: URL(fileURLWithPath: "/else/研究 报告.pdf"))]),
       "Reject substituted file with same name")
expect(!AttachmentReference.canRefresh([pendingPDF], with: []), "Cancel if attachment removed")
let quartet = (1...4).map { URL(fileURLWithPath: "/tmp/demo/报告 \($0).pdf") }
let cards = quartet.map { AttachmentReference(name: $0.lastPathComponent, url: nil) }
let recovered = AttachmentLookup(cards, indexed: Array(quartet.reversed()), transfers: quartet)
expect(recovered.verified && recovered.urls == quartet, "Recover four pathless cards in composer order")
expect(!AttachmentLookup(cards, indexed: quartet, transfers: []).verified, "A name-only result needs confirmation")
expect(AttachmentLookup(cards, indexed: quartet + [URL(fileURLWithPath: "/tmp/报告 1.pdf")], transfers: []).urls.isEmpty,
       "No partial upload when a name is ambiguous")
expect(AttachmentLookup(cards, indexed: Array(quartet.dropLast()), transfers: []).urls.isEmpty, "No partial upload on missing file")
expect(AttachmentLookup([cards[0],cards[0]], indexed: quartet, transfers: quartet).urls.isEmpty, "Reject duplicate cards")
let longPDF = String(repeating: "甲乙😀\n", count: 16000) + "最后一页"
let chunks = AttachmentBatch.split(longPDF)
expect(chunks.count > 1 && chunks.allSatisfy { $0.utf8.count <= 24000 } && chunks.joined() == longPDF,
       "Batch long OCR text without dropping the last page or splitting Unicode")
expect(AttachmentBatch.split("short") == ["short"], "Keep small requests in one pass")
let fixture = AttachmentDocument(name: "sales.csv", text: String(repeating: "猫", count: 5000))
expect(fixture.text.count == 5000, "Preserve the entire Unicode document")
let review = PromptContext(files: [fixture])
let plain = review.request("解释销售数据", detail: .balanced, decision: .textOnly)
expect(!plain.contains("sales.csv") && !plain.contains("猫"), "Skipping excludes file names and content")
expect(review.request("原文", detail: .detailed, decision: .include).hasSuffix(review.attachmentText),
       "Automatic request contains full attachment text")
expect(Set(PromptDetail.allCases.map { review.request("原文", detail: $0, decision: .textOnly) }).count == 3,
       "All three levels send distinct instructions")
expect(AttachmentReference.parse("移除附件 sales.csv")?.name == "sales.csv", "Recognize attachment filename")
expect(AttachmentReference.parse("https://example.org/guide.pdf") == nil, "Web URLs are not local attachments")
expect(AttachmentReference.parse("添加照片和文件") == nil, "Ignore add-file controls")

let desktop = CGRect(x: -1280, y: 40, width: 1280, height: 700)
let hudSize = CGSize(width: 290, height: 42)
for target in [CGRect(x: -1272, y: 50, width: 12, height: 18),
               CGRect(x: -34, y: 710, width: 20, height: 20)] {
    let frame = FeedbackPlacement.frame(anchor: target, visible: desktop, size: hudSize)
    expect(desktop.contains(frame) && !frame.intersects(target), "HUD fits secondary display without covering selection")
}
expect(FeedbackPhase.running(count: 32, seconds: 0).label(.chinese).contains("32 字"), "Show actual selected character count")
expect(FeedbackPhase.running(count: 32, seconds: 3).label(.chinese).contains("3 秒"), "Show elapsed time while waiting")
expect(FeedbackPhase.cancelled.label(.chinese) == "已取消，原文已保留", "Explicitly confirm cancellation")
expect(!FeedbackPhase.cancelled.isBusy && !FeedbackPhase.applied.isBusy, "Terminal messages stop spinning")

expect(
    ProgressIndicator(elapsedSeconds: 3, frameIndex: 0, language: .chinese).text ==
        "[OpenPE ⠋] 正在优化 3s",
    "Chinese progress starts in optimizing state"
)
expect(
    ProgressIndicator(elapsedSeconds: 20, frameIndex: 5, language: .chinese).text ==
        "[OpenPE ⠴] 仍在生成 20s",
    "Chinese progress exposes continued generation"
)
expect(
    ProgressIndicator(elapsedSeconds: 50, frameIndex: 7, language: .chinese).text ==
        "[OpenPE ⠧] 网络较慢 50s",
    "Chinese progress exposes slow network state"
)

do {
    let configuration = try RuntimeConfiguration(
        environment: [:],
        localeIdentifier: "zh_CN",
        userName: "tester"
    )
    expect(
        configuration.allowedBundleIdentifiers == Set(["com.openai.codex"]),
        "Default hotkey scope is Codex only"
    )
    expect(configuration.progressLanguage == .chinese, "Locale selects Chinese progress")
    expect(configuration.hotKeyShortcut.displayName == "Option+Q", "Default macOS hotkey is Option+Q")
} catch {
    failures += 1
    print("FAIL: Default configuration threw \(error)")
}

do {
    let configuration = try RuntimeConfiguration(
        environment: [
            "OPENPE_ENDPOINT": "http://localhost:19000/v1/prompt-enhance",
            "OPENPE_HOTKEY_TIMEOUT_SECONDS": "45",
            "OPENPE_ALLOWED_BUNDLE_IDS": "com.openai.codex, com.apple.TextEdit",
            "OPENPE_PROGRESS_LANGUAGE": "en",
            "OPENPE_HOTKEY": "command+shift+p"
        ],
        localeIdentifier: "zh_CN",
        userName: "tester"
    )
    expect(configuration.requestTimeout == 45, "Timeout override is parsed")
    expect(
        configuration.allowedBundleIdentifiers.contains("com.apple.TextEdit"),
        "Additional test application can be allowed explicitly"
    )
    expect(configuration.progressLanguage == .english, "Language override is parsed")
    expect(configuration.hotKeyShortcut.displayName == "Command+Shift+P", "Hotkey override is parsed")
} catch {
    failures += 1
    print("FAIL: Override configuration threw \(error)")
}

do {
    _ = try HotKeyShortcut("q")
    failures += 1
    print("FAIL: Modifier-free hotkey was accepted")
} catch {
    print("PASS: Modifier-free hotkey is rejected")
}

do {
    _ = try HotKeyShortcut("option+escape")
    failures += 1
    print("FAIL: Unsupported hotkey key was accepted")
} catch {
    print("PASS: Unsupported hotkey key is rejected")
}

do {
    _ = try HotKeyShortcut("option+alt+q")
    failures += 1
    print("FAIL: Duplicate macOS modifier alias was accepted")
} catch {
    print("PASS: Duplicate macOS modifier alias is rejected")
}

do {
    _ = try RuntimeConfiguration(
        environment: ["OPENPE_ENDPOINT": "not a URL"],
        localeIdentifier: "en_US",
        userName: "tester"
    )
    failures += 1
    print("FAIL: Invalid endpoint was accepted")
} catch {
    print("PASS: Invalid endpoint is rejected")
}

do {
    _ = try RuntimeConfiguration(
        environment: ["OPENPE_ENDPOINT": "https://example.com/v1/prompt-enhance"],
        localeIdentifier: "en_US",
        userName: "tester"
    )
    failures += 1
    print("FAIL: Remote OpenPE endpoint was accepted")
} catch {
    print("PASS: Remote OpenPE endpoint is rejected")
}

do {
    _ = try RuntimeConfiguration(
        environment: ["OPENPE_ENDPOINT": "http://token@127.0.0.1:18980/v1/prompt-enhance"],
        localeIdentifier: "en_US",
        userName: "tester"
    )
    failures += 1
    print("FAIL: OpenPE endpoint with embedded credentials was accepted")
} catch {
    print("PASS: OpenPE endpoint with embedded credentials is rejected")
}

do {
    let configuration = try RuntimeConfiguration(
        environment: ["OPENPE_ENDPOINT": "http://[::1]:18980/v1/prompt-enhance"],
        localeIdentifier: "en_US",
        userName: "tester"
    )
    expect(configuration.endpoint.host == "::1", "IPv6 loopback OpenPE endpoint is accepted")
} catch {
    failures += 1
    print("FAIL: IPv6 loopback OpenPE endpoint threw \(error)")
}

do {
    let data = Data(#"{"enhanced_prompt":"Review the login flow."}"#.utf8)
    let response = try JSONDecoder().decode(EnhancementResponse.self, from: data)
    expect(response.enhancedPrompt == "Review the login flow.", "OpenPE response contract decodes")
} catch {
    failures += 1
    print("FAIL: OpenPE response decoding threw \(error)")
}

if let current = ReleaseVersion("0.4.0"),
   let newer = ReleaseVersion("v0.5.0"),
   let equivalent = ReleaseVersion("0.4") {
    expect(current < newer, "Newer GitHub release versions are detected")
    expect(current == equivalent, "Missing release version components default to zero")
} else {
    failures += 1
    print("FAIL: Valid release versions were rejected")
}
expect(ReleaseVersion("release-latest") == nil, "Invalid release versions are rejected")

do {
    let cache = SecretValueCache<String, String>()
    let counterLock = NSLock()
    var loadCount = 0
    var values = [String]()
    let valuesLock = NSLock()

    DispatchQueue.concurrentPerform(iterations: 16) { _ in
        let value = cache.value(for: "api-key") {
            counterLock.lock()
            loadCount += 1
            counterLock.unlock()
            Thread.sleep(forTimeInterval: 0.01)
            return "secret"
        }
        if let value {
            valuesLock.lock()
            values.append(value)
            valuesLock.unlock()
        }
    }

    expect(loadCount == 1, "Concurrent credential callers perform one underlying Keychain read")
    expect(values == Array(repeating: "secret", count: 16), "All credential callers receive the cached value")

    var missingLoadCount = 0
    expect(cache.value(for: "missing") {
        missingLoadCount += 1
        return nil
    } == nil, "A missing credential is reported")
    expect(cache.value(for: "missing") {
        missingLoadCount += 1
        return "unexpected"
    } == nil, "A declined or missing credential is not queried repeatedly")
    expect(missingLoadCount == 1, "Missing credentials are cached for the current app session")
    cache.store("saved", for: "missing")
    expect(cache.value(for: "missing") { "unexpected" } == "saved", "Saving replaces a cached missing credential")
}

let requiredLaunchAgents = Set([
    "com.openpe.promptenhancer.hotkey",
    "com.openpe.promptenhancer.server"
])
expect(
    !LaunchAgentReadiness.needsRepair(
        loadedLabels: requiredLaunchAgents
    ),
    "Fully loaded macOS background services do not require repair"
)
expect(
    LaunchAgentReadiness.needsRepair(
        loadedLabels: ["com.openpe.promptenhancer.server"]
    ),
    "A missing hotkey helper requires repair"
)
expect(
    LaunchAgentReadiness.needsRepair(loadedLabels: []),
    "Unloaded macOS background services require repair"
)

do {
    let target = try DraftSelection(document: "甲\n乙", range: NSRange(location: 0, length: 3), selected: "甲\u{2029}乙")
    expect(target.replacing(with: "结果") == "结果", "Replace multiline rich text once")
} catch {
    failures += 1
    print("FAIL: multiline rich-text selection: \(error.localizedDescription)")
}

do {
    let original = "🐈\r\n甲\r\n乙尾"
    let reported = NSRange(location: 3, length: 3)
    let target = try DraftSelection(document: original, range: reported, selected: "甲\n乙")
    expect(target.matches(document: original, range: reported), "Track raw AX offsets")
    expect(!target.matches(document: "🐈\n甲\n乙尾", range: reported), "Reject changed draft even when normalized text matches")
    expect(target.replacing(with: "结果") == "🐈\r\n结果尾", "Map normalized offsets without touching neighbors")
} catch {
    failures += 1
    print("FAIL: multiline offsets: \(error.localizedDescription)")
}

do {
    let original = "前\n甲\n乙尾"
    let reported = NSRange(location: 3, length: 4)
    let target = try DraftSelection(document: original, range: reported, selected: "甲\r\n乙")
    expect(target.replacing(with: "结果") == "前\n结果尾", "Map CRLF offsets into LF text")
    let confirms = target.pasteVerifier(for: "新\n文")
    expect(confirms("前\r\n新\r\n文尾") && !confirms("前\n新\n文改"), "Verify paste including surrounding text")
    expect(!target.matches(document: original, range: NSRange(location: 2, length: 4)), "Reject moved selection")
    expect((try? DraftSelection(document: original, range: reported, selected: "甲\r\n丙")) == nil, "Reject stale multiline text")
} catch {
    failures += 1
    print("FAIL: reverse multiline offsets: \(error.localizedDescription)")
}

do {
    let draft = "🐈  prompt\n尾"
    let range = NSRange(location: 2, length: 9)
    let target = try DraftSelection(document: draft, range: range, selected: "  prompt\n")
    expect(target.matches(document: draft, range: range), "Unchanged UTF-16 selection stays valid")
    expect(!target.matches(document: "🐈  prompt\n改", range: range), "Reject edits outside selection")
    expect(!target.matches(document: draft, range: NSRange(location: 11, length: 0)), "Respect collapsed selection")
    expect(target.replacing(with: "  result\n") == "🐈  result\n尾", "One edit preserves boundaries")
    expect((try? DraftSelection(document: draft, range: range, selected: "prompt")) == nil,
           "Reject inconsistent accessibility snapshot")
} catch {
    failures += 1
    print("FAIL: Undoable replacement planning threw \(error)")
}

do {
    let boundary = try InlineTextBoundary("\n  original prompt  \n")
    let restored = try boundary.restoringBoundary(around: "improved prompt")
    let normalized = try boundary.restoringBoundary(around: "  improved prompt  ")
    expect(boundary.requestText == "original prompt", "Request text excludes selection boundary whitespace")
    expect(
        restored == "\n  improved prompt  \n",
        "Final replacement preserves selection boundary whitespace"
    )
    expect(
        normalized == "\n  improved prompt  \n",
        "Model boundary whitespace is normalized before restoring the selection boundary"
    )
} catch {
    failures += 1
    print("FAIL: Inline text boundary handling threw \(error)")
}

let refusal = AttachmentRefusal(body: Data(#"{"error":{"code":"insufficient_quota","message":"private draft"}}"#.utf8))
expect(refusal == .quota, "Classify provider quota refusal without copying private response")
expect(AttachmentRefusal(body: Data("<html>403</html>".utf8)) == .unknown, "Unknown 403 keeps neutral guidance")
expect(AttachmentRefusal(body: Data(#"{"error":{"code":"model_not_found"}}"#.utf8)) == .model, "Distinguish model access refusal")

if failures > 0 {
    print("\(failures) self-test(s) failed")
    exit(EXIT_FAILURE)
}

print("All core self-tests passed")
