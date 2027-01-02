import AppKit
import SwiftUI
import os

extension SessionHistory {
    static func checkTheme() {
        let original = PreferencesStore.fileURL
        PreferencesStore.fileURL = original.deletingLastPathComponent().appendingPathComponent("theme.json")
        defer { PreferencesStore.fileURL = original }
        let choice = Theme.Choice.shared
        precondition(choice.style == .standard && Theme.Radius.row == 8.zoomed)
        let store = PreferencesStore()
        store.toggleFavorite("/sample")
        choice.style = .terminal
        precondition(Theme.Radius.row == 0 && Theme.Choice().style == .terminal)
        // The transcript and the message boxes are text views with fonts of their own.
        precondition(Theme.Typeface.message.isFixedPitch && Theme.Typeface.answer(heading: 1).isFixedPitch)
        store.recordZoom(120)
        precondition(PreferencesStore().data.theme == .terminal)
        choice.style = .foobar
        precondition(PreferencesStore().data.theme == .foobar && Theme.Radius.composer == 16.zoomed)
        precondition(Theme.Typeface.message.familyName == "Exo 2")
        choice.style = .standard
        precondition(PreferencesStore().data.theme == .standard && Theme.Radius.row == 8.zoomed)
        precondition(!Theme.Typeface.message.isFixedPitch)
        let json = try! String(contentsOf: PreferencesStore.fileURL, encoding: .utf8)
        for invalid in [#""Terminal""#, #""future""#, "123"] {
            let edited = json.replacingOccurrences(of: #""default""#, with: invalid)
            try! Data(edited.utf8).write(to: PreferencesStore.fileURL)
            let data = PreferencesStore().data
            precondition(data.theme == .standard && data.favorites == ["/sample"])
        }
    }

    static func checkZoom() {
        // Up to the limit, down to the other one and back, 10 points at a time.
        var saved: [Int] = []
        let zoom = Zoom(saved: nil) { saved.append($0) }
        precondition(zoom.percent == 100 && zoom.scale == 1)
        for _ in 0..<12 { zoom.zoomIn() }
        precondition(zoom.percent == 200 && !zoom.canZoomIn && zoom.canZoomOut)
        for _ in 0..<15 { zoom.zoomOut() }
        precondition(zoom.percent == 70 && zoom.canZoomIn && !zoom.canZoomOut)
        for _ in 0..<3 { zoom.zoomIn() }
        precondition(zoom.percent == 100 && zoom.scale == 1)
        zoom.reset()  // Already there, so nothing is saved.
        precondition(
            saved == [
                110, 120, 130, 140, 150, 160, 170, 180, 190, 200,
                190, 180, 170, 160, 150, 140, 130, 120, 110, 100, 90, 80, 70, 80, 90, 100,
            ])
        zoom.zoomOut()
        zoom.reset()
        precondition(zoom.percent == 100 && saved.suffix(2) == [90, 100])

        // A saved value that was edited by hand never costs the rest of the file.
        func opened(_ value: String?) -> Int {
            let field = value.map { ",\"zoom\":\($0)" } ?? ""
            let file = Data(
                #"{"version":1,"recents":[],"favorites":["/a"],"agentPreferences":{},"projectPreferences":{}\#(field)}"#
                    .utf8)
            let data = try! JSONDecoder().decode(PreferencesData.self, from: file)
            precondition(data.favorites == ["/a"])
            // Written and read again, it stays the same.
            let again = try! JSONDecoder().decode(
                PreferencesData.self, from: JSONEncoder().encode(data))
            precondition(again.favorites == ["/a"] && again.zoom?.percent == data.zoom?.percent)
            return Zoom(saved: data.zoom?.percent).percent
        }
        precondition(
            [nil, "null", "\"large\"", "[130]", "true"].map(opened) == [100, 100, 100, 100, 100])
        precondition(
            ["0", "-50", "9999", "113", "130", "116.5"].map(opened) == [70, 70, 200, 110, 130, 120])

        // The keys, also with the number pad and caps lock.
        precondition(
            Zoom.command(for: "+", [.command, .shift]) == .zoomIn
                && Zoom.command(for: "=", .command) == .zoomIn)
        precondition(
            Zoom.command(for: "+", [.command, .numericPad]) == .zoomIn
                && Zoom.command(for: "-", [.command, .capsLock]) == .zoomOut)
        precondition(Zoom.command(for: "0", .command) == .reset)
        precondition(
            Zoom.command(for: "+", .shift) == nil
                && Zoom.command(for: "-", [.command, .option]) == nil)
        precondition(
            Zoom.command(for: "=", [.command, .shift]) == nil
                && Zoom.command(for: "1", .command) == nil)
    }

    static func checkDaysLog() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("new/days.txt")
        func day(_ day: Int, hour: Int) -> Date {
            Calendar(identifier: .gregorian).date(
                from: DateComponents(year: 2026, month: 1, day: day, hour: hour))!
        }
        for date in [day(2, hour: 0), day(2, hour: 23), day(3, hour: 0)] {
            DaysLog.record(date, in: file)
        }
        precondition((try? String(contentsOf: file, encoding: .utf8)) == "2026-01-02\n2026-01-03\n")
        DaysLog.record(in: folder)  // A folder cannot be written as a file; must not crash.
    }

}
