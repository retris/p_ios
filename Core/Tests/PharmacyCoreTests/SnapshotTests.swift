import Foundation
import Synchronization
import Testing
@testable import PharmacyCore

private let now = try! Date("2027-02-01T12:00:00Z", strategy: .iso8601)
private let remote = URL(string: "https://example.invalid/pharmacies.json")!

private func snapshot(_ updatedAt: String, count: Int = 100) -> Data {
    let places = (0..<count).map { #"{"id":"node/\#($0)","lat":60,"lon":25}"# }.joined(separator: ",")
    return Data(#"{"source":"s","licence":"l","updatedAt":"\#(updatedAt)","pharmacies":[\#(places)]}"#.utf8)
}

/// A store with its own folder, and a server that gives the same answer every time and counts requests.
private struct Setup {
    let store: SnapshotStore
    let requests: @Sendable () -> Int

    init(bundled: Data = snapshot("2027-01-01T00:00:00Z"), status: Int = 200, answer: Data?) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "bundled.json")
        try bundled.write(to: file)
        let count = Counter()
        requests = { count.value.withLock { $0 } }
        store = SnapshotStore(bundled: file, remote: remote, directory: folder.appending(path: "data")) { _ in
            count.value.withLock { $0 += 1 }
            guard let answer else { throw URLError(.notConnectedToInternet) }
            return (answer, status)
        }
    }

    private final class Counter: Sendable { let value = Mutex(0) }
}

@Test func usesANewerDownloadAfterwards() async throws {
    let setup = try Setup(answer: snapshot("2027-01-25T00:00:00Z", count: 101))
    let bundled = try await setup.store.load()
    #expect(await setup.store.refresh(current: bundled, now: now)?.pharmacies.count == 101)
    #expect(try await setup.store.load().pharmacies.count == 101)
}

@Test func checksAtMostOnceADay() async throws {
    let setup = try Setup(status: 404, answer: Data("Not found".utf8))
    let data = try await setup.store.load()
    for hours in [0, 1, 23] {
        #expect(await setup.store.refresh(current: data, now: now.addingTimeInterval(Double(hours) * 3600)) == nil)
    }
    #expect(setup.requests() == 1)
    _ = await setup.store.refresh(current: data, now: now.addingTimeInterval(25 * 3600))
    #expect(setup.requests() == 2)
}

@Test func triesAgainSoonAfterBeingOffline() async throws {
    let setup = try Setup(answer: nil)
    let data = try await setup.store.load()
    _ = await setup.store.refresh(current: data, now: now)
    _ = await setup.store.refresh(current: data, now: now)
    #expect(setup.requests() == 2)
}

@Test(arguments: [
    ("older", snapshot("2026-12-01T00:00:00Z")),
    ("same age", snapshot("2027-01-01T00:00:00Z")),
    ("from the future", snapshot("2027-03-01T00:00:00Z")),
    ("too few pharmacies", snapshot("2027-01-25T00:00:00Z", count: 94)),
    ("not the right format", Data("<html>".utf8)),
    ("too large", snapshot("2027-01-25T00:00:00Z") + Data(repeating: 32, count: 5_000_000)),
])
func keepsTheOldDataWhenTheDownloadIs(reason: String, answer: Data) async throws {
    let setup = try Setup(answer: answer)
    let data = try await setup.store.load()
    #expect(await setup.store.refresh(current: data, now: now) == nil)
    #expect(try await setup.store.load().updatedAt == data.updatedAt)
}

@Test func rejectsInvalidData() {
    for json in [snapshot("2027-01-01T00:00:00Z", count: 0), snapshot("yesterday"), Data()] {
        #expect(throws: (any Error).self) { try PharmacyData(json: json) }
    }
}

@Test func warnsAboutDataOlderThanThirtyDays() throws {
    let data = try PharmacyData(json: snapshot("2027-01-01T12:00:00Z"))
    #expect(!data.isOld(at: now.addingTimeInterval(-2 * 86_400)))
    #expect(data.isOld(at: now))
}
