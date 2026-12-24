@testable import LoomDesktop
import LoomCompiler
import LoomCore
import XCTest

final class FadePictures: XCTestCase {
    private func row(_ title: String, _ value: String) -> String {
        "HStack(spacing: 0) { Text(\"\(title)\").font(size: 15).color(\"#000000\") Spacer() Text(\"\(value)\").font(size: 15).color(\"#8e8e93\") }.padding(leading: 16, trailing: 16).frame(height: 44).fillWidth()"
    }

    private func source(_ on: Bool) -> String {
        """
        state on = \(on)
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                \(row("Notifications", "Tap"))
                if on {
                    \(row("Sound", "Note"))
                    \(row("Show previews", "Always"))
                }
                \(row("Badge", "Unread chats"))
            }.fillWidth().background("#ffffff").cornerRadius(12).clip()
            if on { Text("Previews show the text of new messages.").font(size: 13).color("#8e8e93").padding(leading: 16) }
        }.padding(16).fillWidth().fillHeight().background("#efeff4")
        """
    }

    func testPictures() throws {
        for shows in [true, false] {
            for time in [1, 1.05, 1.1, 1.15, 1.2] {
                let stage = try PaintStage(source(!shows), CGSize(width: 360, height: 260))
                stage.session.structuralAnimation = 0.2
                stage.session.flushed = { [transitions = stage.painter.transitions] in transitions.flushed($0, animation: $1) }
                stage.painter.follow(stage.session)
                stage.before = { [runtime = stage.session.runtime] in if $0 == 1 { runtime.set("on", .bool(shows)) } }
                XCTAssertFalse(try (time == 1 ? stage.shot(0, 1) : stage.shot(0, 1, time)).isEmpty)
            }
        }
    }
}
