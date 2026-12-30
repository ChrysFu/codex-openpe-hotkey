import Foundation

// Allow-list structured codes. Provider messages may echo the document or credentials.
public enum AttachmentRefusal: String, LocalizedError {
    case quota, model, policy, unknown

    public init(body: Data) {
        guard body.count <= 65_536,
              let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let error = root["error"] as? [String: Any] else { self = .unknown; return }
        let code = (error["code"] as? String) ?? (error["type"] as? String)
        switch code?.lowercased() {
        case "insufficient_quota", "quota_exceeded": self = .quota
        case "model_not_found", "model_not_allowed", "model_access_denied": self = .model
        case "content_policy_violation", "content_filter": self = .policy
        default: self = .unknown
        }
    }

    public var errorDescription: String? { "Attachment HTTP 403: " + rawValue }

    public var guidance: String {
        switch self {
        case .quota: return "请检查服务商额度"
        case .model: return "请在设置中选择有权限的模型"
        case .policy: return "服务商内容策略限制了请求"
        case .unknown: return "请检查模型权限或联系服务商"
        }
    }
}
