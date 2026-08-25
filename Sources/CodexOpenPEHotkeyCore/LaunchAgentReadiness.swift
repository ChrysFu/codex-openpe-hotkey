import Foundation

public enum LaunchAgentReadiness {
    public static let requiredLabels = Set([
        "com.openpe.promptenhancer.hotkey",
        "com.openpe.promptenhancer.server"
    ])

    public static func needsRepair(loadedLabels: Set<String>) -> Bool {
        !requiredLabels.isSubset(of: loadedLabels)
    }
}
