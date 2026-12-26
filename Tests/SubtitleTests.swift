import XCTest

final class SRTParserTests: XCTestCase {
    func testParsesWindowsLineEndingsAndMultipleLines() {
        let cues = SRTParser.parse("1\r\n00:00:01,000 --> 00:00:02,500\r\nHello\r\nthere\r\n\r\n2\r\n01:02:03,004 --> 01:02:04,000\r\nBye\r\n")
        XCTAssertEqual(cues, [
            Cue(start: 1, end: 2.5, text: "Hello\nthere"),
            Cue(start: 3723.004, end: 3724, text: "Bye"),
        ])
    }

    func testToleratesMessyFiles() {
        // A subtitle that is a number, a blank line inside a subtitle, no blank line between
        // subtitles, no index, "." decimals, no hours, and positioning after the times.
        let cues = SRTParser.parse("""
        1
        00:00:01,000 --> 00:00:02,000
        42

        2
        00:00:03.000 --> 00:00:04.000 X1:100 X2:200
        a

        b
        3
        00:05,500 --> 00:06,000
        c

        00:00:07,000 --> 00:00:08,000
        d
        """)
        XCTAssertEqual(cues.map(\.text), ["42", "a\n\nb", "c", "d"])
        XCTAssertEqual(cues[2].start, 5.5)
    }

    func testDecodesCommonEncodings() throws {
        let source = "1\n00:00:01,000 --> 00:00:02,000\nNão, você não está em São Paulo. Coração!\n"
        let expected = "Não, você não está em São Paulo. Coração!"
        for encoding in [String.Encoding.utf8, .utf16, .windowsCP1252] {
            let data = try XCTUnwrap(source.data(using: encoding))
            XCTAssertEqual(try SRTParser.parse(data).first?.text, expected, "\(encoding)")
        }
        XCTAssertEqual(try SRTParser.parse(Data([0xEF, 0xBB, 0xBF]) + Data(source.utf8)).count, 1)
    }

    func testRejectsOtherFiles() {
        XCTAssertThrowsError(try SRTParser.parse(Data("just some text".utf8)))
    }

    func testMarkup() {
        let cue = Cue(start: 0, end: 1, text: "{\\an8}<i>Hi</i> <font color=\"#ff0000\">1 < 2</font>")
        XCTAssertEqual(String(cue.attributedText.characters), "Hi 1 < 2")
        XCTAssertEqual(cue.attributedText.runs.first?.inlinePresentationIntent, .emphasized)
    }
}

@MainActor
final class SubtitlePlayerTests: XCTestCase {
    private var clock: TimeInterval = 100
    private lazy var player: SubtitlePlayer = {
        let player = SubtitlePlayer(now: { [unowned self] in clock })
        player.load([Cue(start: 1, end: 2, text: "a"), Cue(start: 5, end: 8, text: "b")], name: "x")
        return player
    }()

    func testPlayPauseAndEnd() {
        player.play()
        clock += 1.5
        player.tick()
        XCTAssertEqual(player.time, 1.5)
        XCTAssertEqual(player.activeCues.map(\.text), ["a"])

        player.pause()
        clock += 60
        player.tick()
        XCTAssertEqual(player.time, 1.5)

        player.play()
        clock += 60
        player.tick()
        XCTAssertEqual(player.time, 8)
        XCTAssertFalse(player.isPlaying)

        player.play()
        XCTAssertEqual(player.time, 0)
    }

    func testSeeking() {
        player.nextCue()
        XCTAssertEqual(player.time, 1)
        player.nextCue()
        XCTAssertEqual(player.activeCues.map(\.text), ["b"])
        player.skip(1)
        player.previousCue()
        XCTAssertEqual(player.time, 5)
        player.previousCue()
        XCTAssertEqual(player.time, 1)
        player.skip(-5)
        XCTAssertEqual(player.time, 0)
        player.seek(to: 999)
        XCTAssertEqual(player.time, 8)
    }
}
