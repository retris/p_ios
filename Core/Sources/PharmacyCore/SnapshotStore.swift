import Foundation

/// Keeps the newest pharmacy data: the copy in the app, or a newer one downloaded later.
public actor SnapshotStore {
    public typealias Fetch = @Sendable (URL) async throws -> (data: Data, status: Int)

    static let checkInterval: TimeInterval = 86_400
    static let maximumBytes = 5_000_000

    private let bundled: URL
    private let remote: URL
    private let directory: URL
    private let fetch: Fetch

    public init(bundled: URL, remote: URL, directory: URL, fetch: @escaping Fetch) {
        self.bundled = bundled
        self.remote = remote
        self.directory = directory
        self.fetch = fetch
    }

    private var downloaded: URL { directory.appending(path: "pharmacies.json") }
    /// Holds the time of the last check as text, so no file timestamps need to be read.
    private var lastCheck: URL { directory.appending(path: "last-check.txt") }

    public func load() throws -> PharmacyData {
        let original = Result { try PharmacyData(json: Data(contentsOf: bundled)) }
        guard let newer = try? PharmacyData(json: Data(contentsOf: downloaded)) else { return try original.get() }
        if case .success(let data) = original, data.updatedAt >= newer.updatedAt { return data }
        return newer
    }

    /// Looks for newer data at most once a day. Returns it only if it passed every check.
    public func refresh(current: PharmacyData, now: Date) async -> PharmacyData? {
        if let text = try? String(contentsOf: lastCheck, encoding: .utf8), let last = Double(text) {
            let elapsed = now.timeIntervalSince1970 - last
            // A negative value means the device clock was changed.
            if (0..<Self.checkInterval).contains(elapsed) { return nil }
        }
        // A failed connection doesn't count as a check, so the next launch tries again.
        guard let (json, status) = try? await fetch(remote) else { return nil }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? String(now.timeIntervalSince1970).write(to: lastCheck, atomically: true, encoding: .utf8)

        guard status == 200, let next = Self.accept(json, replacing: current, now: now) else { return nil }
        try? json.write(to: downloaded, options: .atomic)
        return next
    }

    /// A damaged, older or suspiciously small file must not replace data that works.
    static func accept(_ json: Data, replacing current: PharmacyData, now: Date) -> PharmacyData? {
        guard json.count <= maximumBytes,
              let next = try? PharmacyData(json: json),
              next.updatedAt > current.updatedAt,
              next.updatedAt <= now.addingTimeInterval(86_400),
              Double(next.pharmacies.count) >= Double(current.pharmacies.count) * 0.95
        else { return nil }
        return next
    }
}
