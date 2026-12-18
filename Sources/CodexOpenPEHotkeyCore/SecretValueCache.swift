import Foundation

public final class SecretValueCache<Key: Hashable, Value> {
    private enum Entry {
        case value(Value)
        case missing
    }

    private let lock = NSLock()
    private var entries: [Key: Entry] = [:]

    public init() {}

    public func value(for key: Key, load: () -> Value?) -> Value? {
        lock.lock()
        defer { lock.unlock() }

        if let entry = entries[key] {
            switch entry {
            case .value(let value): return value
            case .missing: return nil
            }
        }

        guard let value = load() else {
            entries[key] = .missing
            return nil
        }
        entries[key] = .value(value)
        return value
    }

    public func store(_ value: Value?, for key: Key) {
        lock.lock()
        entries[key] = value.map(Entry.value) ?? .missing
        lock.unlock()
    }

    public func valueIfPresent(for key: Key) -> Value? {
        lock.lock()
        defer { lock.unlock() }
        guard case .value(let value) = entries[key] else { return nil }
        return value
    }

    public func removeValue(for key: Key) {
        lock.lock()
        entries.removeValue(forKey: key)
        lock.unlock()
    }
}
