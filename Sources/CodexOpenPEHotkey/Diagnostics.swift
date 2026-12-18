import Foundation

enum Diagnostics {
    private static let formatter = ISO8601DateFormatter()
    private static let lock = NSLock()
    private static let logFileName = Bundle.main.bundleIdentifier?.hasSuffix(".preview") == true
        ? "openpe-hotkey-preview-diagnostics.log"
        : "openpe-hotkey-diagnostics.log"
    private static let logURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/\(logFileName)")
    private static let rotatedLogURL = logURL.appendingPathExtension("previous")
    private static let maximumLogSize: UInt64 = 1_048_576

    static func log(_ message: String) {
        lock.lock()
        defer { lock.unlock() }
        let line = "\(formatter.string(from: Date())) \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        FileHandle.standardError.write(data)
        do {
            try FileManager.default.createDirectory(
                at: logURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if let size = try? logURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
               UInt64(size) >= maximumLogSize {
                try? FileManager.default.removeItem(at: rotatedLogURL)
                try FileManager.default.moveItem(at: logURL, to: rotatedLogURL)
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o600],
                    ofItemAtPath: rotatedLogURL.path
                )
            }
            if !FileManager.default.fileExists(atPath: logURL.path) {
                try Data().write(to: logURL, options: .atomic)
            }
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o600],
                ofItemAtPath: logURL.path
            )
            let handle = try FileHandle(forWritingTo: logURL)
            try handle.seekToEnd()
            try handle.write(contentsOf: data)
            try handle.close()
        } catch {
            // Diagnostics must never interrupt hotkey handling.
        }
    }
}
