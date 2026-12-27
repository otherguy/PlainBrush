@testable import BrushKit
import Foundation
import Testing

struct BrushHeadTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let head = BrushHead(chipID: Data([1]), kind: .white, ringID: 10, useSeconds: 10800, limitSeconds: 21600)!

    /// Sessions of the same length, evenly spread from the first day until now. The use of the head rises with each one.
    private func sessions(
        days: Double, perDay: Double, seconds: Int, chip: UInt8 = 1, use: Int = 10800, usePerSession: Int? = nil
    ) -> [StoredSession] {
        (0 ... Int(days * perDay)).map { index in
            StoredSession(
                number: index, startedAt: now.addingTimeInterval(-Double(index) / perDay * 86400), duration: seconds,
                pressureSeconds: 0,
                head: .init(chipID: Data([chip]), kind: .white, ringID: 10, useSeconds: use - index * (usePerSession ?? seconds))
            )
        }
    }

    /// 10800 s are left.
    @Test(arguments: [(2.0, 120, 45.0), (2.0, 180, 30.0), (1.0, 120, 90.0), (3.0, 60, 60.0)])
    func countsTheDaysFromThePaceOfTheUser(perDay: Double, seconds: Int, days: Double) throws {
        let left = try #require(head.daysLeft(after: sessions(days: 20, perDay: perDay, seconds: seconds), now: now))
        #expect(abs(left - days) < 0.01)
    }

    @Test func followsTheCountOfTheHeadWhenItRisesFasterThanTheBrushing() throws {
        let left = try #require(head.daysLeft(after: sessions(days: 20, perDay: 2, seconds: 120, usePerSession: 150), now: now))
        #expect(abs(left - 36) < 0.01)
    }

    @Test func countsTheSessionsForWhichTheHandleReadNoHead() throws {
        var sessions = sessions(days: 20, perDay: 2, seconds: 120)
        for index in sessions.indices where index % 4 == 0 { sessions[index].head = nil }
        #expect(try abs(#require(head.daysLeft(after: sessions, now: now)) - 45) < 0.01)
    }

    /// Two sessions of two minutes on each day.
    @Test(arguments: [
        (21480, nil), (21360, DateComponents(day: 1)), (19920, DateComponents(day: 7)), (16560, DateComponents(weekOfMonth: 3)),
        (7000, DateComponents(month: 2))
    ] as [(Int, DateComponents?)])
    func showsTheTimeInTheUnitThatFits(use: Int, time: DateComponents?) throws {
        let head = try #require(BrushHead(chipID: Data([1]), kind: .white, ringID: 10, useSeconds: use + 1, limitSeconds: 21600))
        #expect(head.timeLeft(after: sessions(days: 20, perDay: 2, seconds: 120, use: use + 1), now: now) == time)
    }

    @Test func countsOnlyTheSessionsOfThisHead() throws {
        let family = sessions(days: 20, perDay: 2, seconds: 120) + sessions(days: 25, perDay: 2, seconds: 120, chip: 2, use: 9000)
        #expect(try abs(#require(head.daysLeft(after: family, now: now)) - 45) < 0.01)
    }

    @Test func aNewHeadGetsThePaceOfTheOldOne() throws {
        let sessions = sessions(days: 20, perDay: 2, seconds: 120, chip: 2)
        #expect(try abs(#require(head.daysLeft(after: sessions, now: now)) - 45) < 0.01)
    }

    @Test func leavesOutTheDaysWithoutEnoughSessions() {
        #expect(head.daysLeft(after: [], now: now) == nil)
        #expect(head.daysLeft(after: sessions(days: 2, perDay: 2, seconds: 120), now: now) == nil)
        #expect(head.daysLeft(after: sessions(days: 20, perDay: 2, seconds: 120).map { session in
            var undated = session
            undated.startedAt = nil
            return undated
        }, now: now) == nil)
    }

    @Test(arguments: [(10, false), (99, true), (nil, false)] as [(Int?, Bool)])
    func isUnknownOnlyWithARingOfNoKnownProduct(ringID: Int?, isUnknown: Bool) throws {
        let head = try #require(BrushHead(chipID: Data([1]), kind: nil, ringID: ringID, useSeconds: 0, limitSeconds: 21600))
        #expect(head.isUnknown == isUnknown)
    }

    @Test func aDemoBrushingIsAsLongAsItsMode() {
        let running = DemoBrush(elapsed: 159).reading
        #expect(running.mode == .whitePlus)
        #expect(running.target == 160)
        #expect(running.state == .running)
        #expect(DemoBrush(elapsed: 160).reading.routineState == .complete)
    }

    @Test func theDemoBrushShowsAllValuesOfAHead() throws {
        let demo = DemoBrush(now: now)
        let head = try #require(demo.reading.head)
        #expect(head.product == HeadProduct(.optimalWhite, black: true))
        #expect(head.useSeconds == demo.sessions.reduce(0) { $0 + $1.duration })
        #expect(head.timeLeft(after: demo.sessions, now: now) == DateComponents(month: 2))
    }

    @Test func knowsTheProductOfARing() {
        #expect(HeadProduct.byRingID.keys.sorted() == Array(1 ... 22))
        #expect(HeadProduct.byRingID[11]?.letters == "Wc")
        #expect(HeadProduct.byRingID[17] == HeadProduct(.premiumAllInOne, black: true))
    }

    @Test func reportsAnUnknownHead() throws {
        let head = try #require(BrushHead(
            chipID: Data(hex: "04aabbccddeeff"), kind: .gums, ringID: 99, useSeconds: 1527, limitSeconds: 21600
        ))
        let handle = HandleReading.diamondClean9000([.firmware: "312e372e33", .serialNumber: "5345435245544944"])
        let report = Report(about: head, on: handle, software: "Plain Brush 1.0.0 (12), iOS 26.4")
        for part in ["Hi Alex", "Ring ID: 99", "Kind: 2 (gums)", "Limit: not known", "Used: 1527 s", "HX991X, firmware 1.7.3", "1.0.0 (12), iOS 26.4"] {
            #expect(report.mail.contains(part))
        }
        let limited = HandleReading.diamondClean9000([.headLimit: "30750000"])
        #expect(Report(about: head, on: limited, software: "").data.contains("Limit: 30000 s"))
        #expect(!report.mail.contains("SECRETID"))
        #expect(!report.mail.localizedCaseInsensitiveContains("aabbcc"))
        #expect(report.mailURL.absoluteString.hasPrefix("mailto:alex@otherguy.dev?subject=New%20brush%20head"))
        let body = URLComponents(url: report.mailURL, resolvingAgainstBaseURL: false)?.queryItems?.last?.value
        #expect(body?.replacing("\r\n", with: "\n") == report.mail)
        #expect(report.issueURL.absoluteString.hasSuffix("/issues/new?template=brush-head.yml&title=Brush%20head:%20ring%20ID%2099"))
    }
}
