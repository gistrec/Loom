@testable import LoomDesktop
import CLoomHost
import LoomCompiler
import LoomCore
import XCTest

final class FadeProbe: XCTestCase {
    private struct Film {
        let size: CGSize
        let frame: (Double) -> Void
        let step: (Int) -> Bool
    }

    private static var film: Film?

    private func picture(_ film: Film) throws -> Data {
        Self.film = film
        defer { Self.film = nil }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: file) }
        XCTAssertTrue(loom_host_capture(file.path, Float(film.size.width), Float(film.size.height), 1, { _, _, scale, _ in FadeProbe.film?.frame(Double(scale)) },
                                        { _, _, _, _, _, _ in }, { _, _, _, _, _ in }, { _, _, _ in }, { FadeProbe.film?.step(Int($0)) ?? false }))
        return try Data(contentsOf: file)
    }

    private func run(_ suffix: String, _ name: String) throws {
        var state: UInt64 = 0xC0FFEE
        func random(_ limit: Int) -> Int {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return Int(state % UInt64(limit))
        }
        func views(_ depth: Int) -> String {
            (0..<1 + random(3)).map { _ in
                let flag = "f\(random(3))", change = [".zIndex(\(flag) ? 2 : 0)", ".hidden(\(flag))", ".opacity(\(flag) ? 0.4 : 1)", ".scale(\(flag) ? 0.7 : 1)", ".hidden(\(flag)).opacity(f0 ? 0.4 : 1)", "", "", ""][random(8)]
                switch depth == 0 ? 6 : random(7) {
                case 0: return "if \(flag) { \(views(depth - 1)) } else { \(views(depth - 1)) }"
                case 1: return "for n in items key n { \(views(depth - 1)) }"
                case 2: return "if \(flag) { \(views(depth - 1)) }"
                case 3: return "\(["VStack", "HStack", "ZStack", "ViewThatFits"][random(4)]) { \(views(depth - 1)) }" + change + suffix
                case 4: return "ScrollView { VStack { \(views(depth - 1)) } }.frame(width: 150, height: 60)" + suffix
                default: return ["Text(\"t\(random(90))\").font(size: 11)", "Rect().fill(\"accent\").frame(width: \(5 + random(30)), height: 9)"][random(2)] + change + suffix
                }
            }.joined(separator: "\n")
        }
        let size = CGSize(width: 240, height: 260)
        for index in 0..<60 {
            let source = (index % 2 == 0 ? "meta structuralAnimation = 0.15\n" : "") + "state f0 = false\nstate f1 = true\nstate f2 = false\nstate items = [1, 2]\nVStack(spacing: 2) {\n\(views(4))\n}.fillWidth().fillHeight()"
            let changes = (0..<5).map { _ in (what: random(6), animation: [0, 0.15][random(2)]) }
            var pictures: [Data] = [], notes: [String] = []
            for (listed, reuses) in [(true, true), (true, true), (false, true), (false, true), (true, false), (false, false), (true, true)] {
                let screen = try Screen(document: LoomCompiler.compile(source), title: "", size: size, state: [:])
                var time = 0.0, frames: [String] = []
                screen.painter.reusesChildren = listed
                screen.painter.reusesRows = reuses
                screen.clock.uptime = { time }
                try pictures.append(picture(Film(size: size, frame: {
                    let before = (screen.painter.listed, screen.painter.replayed)
                    screen.frame(size, scale: $0, time: time)
                    frames.append("\(time):\(screen.painter.listed - before.0)/\(screen.painter.replayed - before.1)\(screen.painter.transitions.isEmpty ? "" : "f")")
                }, step: { step in
                    guard step < changes.count else { return false }
                    time = Double(step + 1) / 20
                    let (what, animation) = changes[step]
                    screen.change(animation) { runtime in
                        if what < 3 { runtime.set("f\(what)", .bool(step % 2 == 0)) } else if what == 3 { runtime.set("items", .list((0...step).map(Value.int))) }
                    }
                    return true
                })))
                notes.append(frames.joined(separator: " "))
            }
            let kinds = pictures.map { pictures.firstIndex(of: $0) ?? -1 }
            if Set(kinds).count > 1 {
                print("PROBE \(name) \(index) \(kinds)")
                for (kind, note) in zip(kinds, notes) { print("PROBE   \(kind) \(note)") }
            }
        }
        print("PROBE \(name) done")
    }

    func testPlain() throws { try run("", "plain") }

    func testExplicit() throws { try run(".transition(\"fade/0.15/linear|fade/0.15/linear\")", "explicit") }
}
