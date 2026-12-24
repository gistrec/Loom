import XCTest
import LoomCompiler
import LoomCore

final class ComponentArgumentTests: XCTestCase {
    private struct Screen {
        let document: Document
        let runtime: LoomRuntime
        let profiler = LoomProfiler()

        init(_ source: String, libraries: LoomLibraries = .standard) throws {
            document = try LoomCompiler.compile(source, libraries: libraries)
            runtime = LoomRuntime(document: document, libraries: libraries, profiler: profiler)
            _ = runtime.flush()
        }

        var texts: [String] { ComponentArgumentTests.texts(runtime.root) }

        func calls(_ name: String) -> Int { profiler.report(document).rows.first { $0.name == name }?.calls ?? 0 }

        func set(_ name: String, _ value: Value) {
            runtime.set(name, value)
            _ = runtime.flush()
        }
    }

    private static func texts(_ element: Element) -> [String] {
        (element.kind == .text ? [element.style.text] : []) + element.children.flatMap(texts)
    }

    private static let header = """
    state n = 3
    state flag = true
    state other = 1
    state items = [1, 2]
    func load(k) = k <= 0 ? 0 : 1 + load(k - 1)
    func info(k) {
        let size = load(k)
        return ["size": size, "name": "n" + str(k), "list": [k, other]]
    }

    """

    private func calls(_ body: String, _ component: String) throws -> Int {
        try Screen(Self.header + component + "\n" + body).calls("info")
    }

    func testAnArgumentIsEvaluatedOnceForAllItsReads() throws {
        let screen = try Screen(Self.header + """
        component Card(d) {
            VStack { Text(d.name) Text(str(d.size)) Text(str(d.list[1])).opacity(d.size) }.accessibility(d.name)
        }
        Card(d: info(n))
        """)
        XCTAssertEqual(screen.texts, ["n3", "3", "1"])
        XCTAssertEqual(screen.calls("info"), 1)
        screen.set("n", .int(5))
        XCTAssertEqual(screen.texts, ["n5", "5", "1"])
        XCTAssertEqual(screen.calls("info"), 2)
        screen.set("other", .int(7))
        XCTAssertEqual(screen.texts, ["n5", "5", "7"])
        XCTAssertEqual(screen.calls("info"), 3)
        screen.set("flag", .bool(false))
        XCTAssertEqual(screen.calls("info"), 3)
    }

    func testOnlyReadersOfAChangedFieldAreEvaluatedAgain() throws {
        let screen = try Screen(Self.header + """
        func show(x) {
            let text = str(x)
            return "v" + text
        }
        component Card(d) { VStack { Text(show(d.name)) Text(show(d.size)) Text(show(d.list[1])) } }
        Card(d: info(n))
        """)
        XCTAssertEqual(screen.calls("show"), 3)
        screen.set("other", .int(4))
        XCTAssertEqual(screen.texts, ["vn3", "v3", "v4"])
        XCTAssertEqual(screen.calls("show"), 4)
        XCTAssertEqual(screen.calls("info"), 2)
    }

    func testAnArgumentIsSharedThroughNestedComponentsSlotsAndRows() throws {
        let line = "component Line(e) { HStack { Text(e.name) Text(str(e.size)) } }\n"
        XCTAssertEqual(try calls("Card(d: info(n))", line + "component Card(d) { VStack { Line(e: d) Line(e: d) } }"), 1)
        XCTAssertEqual(try calls("Card(d: info(n))", line + "component Box() { VStack { content } }\ncomponent Card(d) { VStack { Text(d.name) Box() { Line(e: d) Text(d.name) } } }"), 1)
        XCTAssertEqual(try calls("Card(d: info(n))", line + "component Box(m) { VStack { slot top(m) } }\ncomponent Card(d) { VStack { Text(d.name) Box(m: 1) { slot top(k) { Text(d.name + str(k)) Line(e: d) } } } }"), 1)
        XCTAssertEqual(try calls("VStack { for item in items { Line(e: info(item)) } }", line), 2)
        XCTAssertEqual(try calls("Page(parts: [[\"n\": n], [\"n\": other]])", line + "component Page(parts) { VStack { inline for part in parts { Line(e: info(part.n)) } } }"), 2)
        XCTAssertEqual(try calls("Line(e: info(n)).padding(4).id(\"line\")", line), 1)
        XCTAssertEqual(try calls("Line()", "component Line(e = info(2)) { HStack { Text(e.name) Text(str(e.size)) } }"), 1)
        XCTAssertEqual(try calls("VStack { let m = info(n)\nLine(e: [...m, \"size\": load(m.size)]) }", line), 1)
        XCTAssertEqual(try calls("Card(d: info(n))", line + "component Card(d) { VStack { Text(d.name) if flag { Line(e: d) } for item in items { Text(d.name) } } }"), 1)
    }

    func testAnArgumentReadOnlyInAHiddenViewIsNotEvaluated() throws {
        let bodies = [
            "if other > 5 { Text(d.name) Text(str(d.size)) }",
            "Text(other > 5 ? d.name + str(d.size) : \"none\")",
            "Text(str(other > 5 && d.size > 1 && d.size < 9))",
            "for item in filter(items, x => x > other + 5) { Text(d.name) Text(str(d.size)) }",
            "Text(str(map(filter(items, x => x > other + 5), x => d.size + d.size)))",
            "Text(\"none\").onTap { n = d.size + d.size }",
        ]
        for body in bodies {
            let screen = try Screen(Self.header + "component Card(d) { VStack { \(body) } }\nCard(d: info(n))")
            XCTAssertEqual(screen.calls("info"), 0, body)
            XCTAssertFalse(screen.document.nodes.contains { $0.kind == .bind }, body)
        }
        let shown = try Screen(Self.header + "component Tag(e) { Text(e.name).opacity(e.size) }\ncomponent Card(d) { VStack { if other > 5 { Tag(e: d) } } }\nCard(d: info(n))")
        XCTAssertEqual(shown.calls("info"), 0)
        shown.set("other", .int(6))
        XCTAssertEqual(shown.texts, ["n3"])
        XCTAssertEqual(shown.calls("info"), 1)
    }

    func testOtherArgumentsStayTheExpressionTheyAre() throws {
        let row = "component Row(d) { HStack { Text(str(d)) Text(str(d)) } }\n"
        let arguments = ["n", "$n", "[n, 2]", "[\"size\": n]", "n + 1", "\"\\(n) rows\"", "random(n)", "uuid(str(n))", "twice(n)", "lucky(n)", "pair(n)", "imageSize(\"a\")", "4", "load(3)"]
        for argument in arguments {
            let source = Self.header + "func twice(x) = x * 2\nfunc lucky(x) = load(x) + random(x)\nfunc pair(x) = [load(x), 1]\n" + row + "Row(d: \(argument))"
            guard let document = try? LoomCompiler.compile(source) else { continue }
            XCTAssertFalse(document.nodes.contains { $0.kind == .bind }, argument)
        }
        for body in ["Box() { slot top(k) { Row(d: load(k)) } }", "VStack { inline for k in [random(n), 1] { Row(d: load(k)) } }", "VStack { inline for k in [[\"text\": str(n), \"size\": load(n)]] { Row(d: k.text) } }",
                     "VStack { let pick = x => random(x)\nRow(d: load(pick(n))) }"] {
            let document = try LoomCompiler.compile(Self.header + row + "component Box() { VStack { slot top(random(n)) } }\n" + body)
            XCTAssertFalse(document.nodes.contains { $0.kind == .bind }, body)
        }
        let once = "component Row(d) { HStack { Text(str(d)) } }\n"
        XCTAssertFalse(try LoomCompiler.compile(Self.header + once + "Row(d: load(n))").nodes.contains { $0.kind == .bind })
        XCTAssertTrue(try LoomCompiler.compile(Self.header + row + "Row(d: load(n))").nodes.contains { $0.kind == .bind })
    }

    func testAHostFunctionIsStillCalledForEachRead() throws {
        var asked = 0
        let libraries = LoomLibraries.standard.merged(with: LoomLibraries())
        libraries.declare(LoomLibrary(name: "api", summary: "Test API", functions: [LoomFunction("api.read", ["key"], kind: .pure, returnType: "int", summary: "Counts")]))
        libraries.implement("api.read") { _ in
            asked += 1
            return .int(asked)
        }
        let row = "import api\n\(Self.header)func ask(k) = load(k) + api.read(k)\ncomponent Row(d) { HStack { Text(str(d)) Text(str(d)) } }\n"
        XCTAssertEqual(try Screen(row + "Row(d: ask(n))", libraries: libraries).texts, ["4", "5"])
        let count = "import text\n\(Self.header)func measured(k) = text.number(str(load(k)))\ncomponent Row(d) { HStack { Text(str(d)) Text(str(d)) } }\n"
        XCTAssertTrue(try Screen(count + "Row(d: measured(n))").document.nodes.contains { $0.kind == .bind })
    }

    func testEveryPureLibraryFunctionIsSharedOrLeftOutOnPurpose() throws {
        let leftOut: Set = ["format.dateTime"]
        for library in [LoomStandardLibrary.text, LoomStandardLibrary.format, LoomStandardLibrary.motion] {
            for function in library.functions where function.kind == .pure {
                let arguments = function.parameters.map { _ in "k" }.joined(separator: ", ")
                let source = "import \(library.name)\nstate n = 1\nfunc asked(k) {\n    let answer = \(function.name)(\(arguments))\n    return [answer, k]\n}\ncomponent Row(d) { HStack { Text(str(d)) Text(str(d)) } }\nRow(d: asked(n))"
                XCTAssertEqual(binds(try LoomCompiler.compile(source)) == 0, leftOut.contains(function.name),
                               "\(function.name): a function whose result depends only on its arguments, the language and the fonts belongs in LoomStandardLibrary.repeatableQueries. One that reads a clock or the screen belongs in leftOut here.")
            }
        }
    }

    private func binds(_ document: Document) -> Int { document.nodes.reduce(0) { $1.kind == .bind ? $0 + 1 : $0 } }

    private final class Language: LoomEnvironment {
        var word: String
        var loomLocale: Locale
        let loomTimeZone = TimeZone(secondsFromGMT: 0) ?? .current

        init(_ word: String, _ locale: String) {
            self.word = word
            loomLocale = Locale(identifier: locale)
        }

        func localized(_ key: String) -> String { word + key }
    }

    private final class Ruler {
        var scale = 1.0
        var asked: [[Value]] = []
        let libraries: LoomLibraries

        init(scale: Double = 1) {
            self.scale = scale
            libraries = LoomLibraries.standard.merged(with: LoomLibraries())
            libraries.implement("text.ink") { [unowned self] arguments in
                asked.append(arguments)
                return .list([.double(Double(arguments[0].text.utf8.count) * self.scale), .double(self.scale), .int(1)])
            }
        }
    }

    func testAChangeOfLanguageFontsOrLibrariesReachesASharedArgumentInTheSameUpdate() throws {
        let source = """
        import text
        state n = 3
        state other = 1
        func label(k) {
            let title = l10n("Rows")
            return ["text": title + formatNumber(k * 1000.5), "width": text.ink(title + str(k), 10)[0]]
        }
        component Row(d) { HStack { Text(d.text) Text(str(d.width)) Text(str(d.width + other)) } }
        VStack { Row(d: ARGUMENT) Text(l10n("End")) }
        """
        let documents = try ["label(n)", Self.separately("label(n)")].map { try LoomCompiler.compile(source.replacingOccurrences(of: "ARGUMENT", with: $0)) }
        XCTAssertTrue(documents[0].nodes.contains { $0.kind == .bind })
        XCTAssertFalse(documents[1].nodes.contains { $0.kind == .bind })
        var languages = documents.map { _ in Language("a", "en_US") }
        var rulers = documents.map { _ in Ruler() }
        let runtimes = documents.indices.map { LoomRuntime(document: documents[$0], environment: languages[$0], libraries: rulers[$0].libraries, trust: .app) }
        func check(_ step: String, _ width: Double, asks: Bool = true, _ change: (Int) -> Void) {
            for index in runtimes.indices {
                rulers[index].asked = []
                change(index)
                _ = runtimes[index].flush()
            }
            let shown = runtimes.map { Self.texts($0.root) }
            XCTAssertEqual(shown[0], shown[1], step)
            XCTAssertTrue(shown[0][0].hasPrefix(languages[0].word + "Rows"), step)
            XCTAssertEqual(shown[0][1], Value.double(width).text, step)
            XCTAssertEqual(shown[0][3], languages[0].word + "End", step)
            XCTAssertEqual(Set(rulers[0].asked), Set(rulers[1].asked), step)
            XCTAssertEqual(rulers[0].asked.isEmpty, !asks, step)
        }
        for ruler in rulers { XCTAssertFalse(ruler.asked.isEmpty) }
        check("language", 8) {
            languages[$0].word = "bcd"
            runtimes[$0].refreshEnvironment()
        }
        let numbers = Self.texts(runtimes[0].root)[0]
        check("number format", 8) {
            languages[$0].loomLocale = Locale(identifier: "de_DE")
            runtimes[$0].refreshEnvironment()
        }
        XCTAssertNotEqual(Self.texts(runtimes[0].root)[0], numbers)
        check("text size", 16) {
            rulers[$0].scale = 2
            runtimes[$0].refreshEnvironment()
        }
        check("a new language without a refresh", 12) {
            languages[$0] = Language("x", "en_US")
            runtimes[$0].environment = languages[$0]
            if $0 == 1 { runtimes[$0].refreshEnvironment() }
            runtimes[$0].set("other", .int(2))
        }
        check("new libraries without a refresh", 18) {
            rulers[$0] = Ruler(scale: 3)
            runtimes[$0].libraries = rulers[$0].libraries
            if $0 == 1 { runtimes[$0].refreshEnvironment() }
            runtimes[$0].set("other", .int(3))
        }
        check("an argument", 21) { runtimes[$0].set("n", .int(40)) }
        check("nothing", 21, asks: false) { runtimes[$0].set("n", .int(40)) }
    }

    func testANewMeasurerReachesASharedArgument() throws {
        final class Host: TextMeasurer, LoomSpanTextLayout {
            var width: CGFloat = 15.5
            func measureText(_ element: Element, maxWidth: CGFloat) -> CGSize { .zero }
            func imageSize(_ element: Element) -> CGSize { .zero }
            func loomSpanTextSize(_ spans: Value, style: Style, maxWidth: CGFloat, lineLimit: Int?) -> (size: CGSize, lines: Int)? { (CGSize(width: width, height: 16), 1) }
        }
        let source = "import text\nstate n = 1\nfunc wide(k) {\n    let size = text.size(\"ab\" + str(k), 17)\n    return size[0]\n}\ncomponent Row(d) { HStack { Text(str(d)) Text(str(d * 2)) } }\n"
        for argument in ["wide(n)", Self.separately("wide(n)")] {
            let host = Host()
            let session = LoomLayoutSession(document: try LoomCompiler.compile(source + "Row(d: \(argument))"), measurer: host)
            let window = CGSize(width: 200, height: 80)
            XCTAssertEqual(Self.texts(session.layout(in: window)), ["15.5", "31"])
            host.width = 20.25
            session.runtime.refreshEnvironment()
            XCTAssertEqual(Self.texts(session.layout(in: window)), ["20.25", "40.5"])
        }
    }

    func testAnActionReadsTheArgumentWhenItRuns() throws {
        let screen = try Screen(Self.header + """
        state seen = 0
        component Row(d) {
            let half = d.size / 2
            HStack { Text(d.name) Text(str(d.size)) }.id("row").onTap { let step = 4; n = n + step; seen = d.size * 10 + half }
        }
        VStack { for item in items { Text(str(item)) } Row(d: info(n)) }
        """)
        var row: Element?
        screen.runtime.root.forEachDescendant { if $0.style.id == "row" { row = $0 } }
        let element = try XCTUnwrap(row)
        screen.runtime.perform(action: try XCTUnwrap(element.style.onTap), on: element)
        _ = screen.runtime.flush()
        XCTAssertEqual(screen.runtime.value(of: "seen"), .double(71.5))
        XCTAssertEqual(screen.texts.suffix(2), ["n7", "7"])
    }

    func testAnArgumentOverTheStepLimitIsNilForEveryRead() throws {
        let screen = try Screen(Self.header + """
        func heavy(k) = count(filter(range(k), x => reduce(range(90), x, (a, b) => a + b % 7) > 0))
        component Row(d) { VStack { Text("a" + str(d ?? "none")) Text(str(d == nil)) } }
        Row(d: heavy(n))
        """)
        XCTAssertEqual(screen.texts, ["a3", "false"])
        screen.set("n", .int(5_000))
        XCTAssertEqual(screen.texts, ["anone", "true"])
        screen.set("n", .int(2))
        XCTAssertEqual(screen.texts, ["a2", "false"])
    }

    func testADocumentAtTheLimitOfLocalsStillCompiles() throws {
        let lets = (0..<Int(LoomRuntimeLimits.actionLocals)).map { "let v\($0) = n + \($0)" }.joined(separator: "\n")
        let source = Self.header + "component Row(d) { VStack { Text(d.name) Text(str(d.size))\n\(lets)\nText(str(v0 + v254)) } }\nRow(d: info(n))"
        XCTAssertEqual(try Screen(source).texts, ["n3", "3", "260"])
    }

    func testALongChainOfComponentsIsAnErrorAndNotACrash() {
        let chain = (0..<20_000).map { "component C\($0)(d) { C\($0 + 1)(d: d) }" }.joined(separator: "\n")
        XCTAssertThrowsError(try LoomCompiler.compile(Self.header + chain + "\ncomponent C20000(d) { Text(str(d)) }\nC0(d: load(n))")) {
            XCTAssertEqual(($0 as? CompileError)?.message, "component C32 expands too deeply")
        }
    }

    func testAComponentUsedAgainReadsItsOwnSharedArgument() throws {
        let screen = try Screen(Self.header + """
        component Line(e) { VStack { Text(e.name) Text(str(e.size)) Text("tap").onTap { other = e.size } Text(str(other)) } }
        component Card(d) { VStack { Text(d.name) Text(str(d.size)) Line(e: d) } }
        VStack { Card(d: info(n)) Card(d: info(n)) Card(d: info(n + 1)) Line(e: info(n)) Line(e: info(n + 1)) }
        """)
        XCTAssertEqual(screen.texts.filter { $0 != "tap" }, ["n3", "3", "n3", "3", "1", "n3", "3", "n3", "3", "1", "n4", "4", "n4", "4", "1", "n3", "3", "1", "n4", "4", "1"])
        XCTAssertEqual(screen.calls("info"), 5)
        var taps: [(Element, Int32)] = []
        screen.runtime.root.forEachDescendant { if let action = $0.style.onTap { taps.append(($0, action)) } }
        let written = taps.map { element, action -> Value? in
            screen.runtime.perform(action: action, on: element)
            return screen.runtime.value(of: "other")
        }
        XCTAssertEqual(written, [.int(3), .int(3), .int(4), .int(3), .int(4)])
    }

    func testSharedArgumentsDoNotMakeADocumentTooDeepToLoad() throws {
        let levels = (0..<22).map { "component C\($0)(d) { VStack { Text(str(d)) Text(str(d)) HStack { C\($0 + 1)(d: load(d)) } } }" }.joined(separator: "\n")
        let document = try LoomCompiler.compile(Self.header + levels + "\ncomponent C22(d) { Text(str(d)) }\nC0(d: load(n))")
        XCTAssertNoThrow(try Document(data: document.encoded()))
    }

    func testAMistakeInAnArgumentKeepsItsPlace() {
        for (argument, message) in [("info(missing)", "missing"), ("info(n, 1)", "info takes 1 argument"), ("info(n).size + gone(2)", "gone")] {
            XCTAssertThrowsError(try LoomCompiler.compile(Self.header + "component Row(d) { HStack { Text(str(d)) Text(str(d)) } }\nVStack {\n    Row(d: \(argument))\n}")) {
                guard let error = $0 as? CompileError else { return XCTFail("\($0)") }
                XCTAssertTrue(error.message.contains(message), "\(error)")
                XCTAssertEqual(error.line, 12, "\(error)")
            }
        }
    }

    private struct Generator {
        var state: UInt64

        mutating func next(_ limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(limit))
        }

        mutating func pick(_ items: [String]) -> String { items[next(items.count)] }

        mutating func value(_ names: [String], _ depth: Int) -> String {
            guard depth > 0 else { return pick(names + ["n", "flag", "other", "items", "2", "nil", "\"t\""]) }
            func inner(_ generator: inout Generator, _ more: [String] = []) -> String { generator.value(names + more, depth - 1) }
            switch next(12) {
            case 0, 1, 2: return "info(\(inner(&self)))"
            case 3: return "(\(inner(&self)) ? \(inner(&self)) : \(inner(&self)))"
            case 4: return "(\(inner(&self)) \(pick(["??", "&&", "||"])) \(inner(&self)))"
            case 5: return "(\(inner(&self)) \(pick(["+", "-", "==", "<"])) \(inner(&self)))"
            case 6: return "\(pick(names)).\(pick(["size", "name", "list"]))"
            case 7: return "map(items, i\(depth) => \(inner(&self, ["i\(depth)"])))"
            case 8: return "[\(inner(&self)), \(inner(&self))][\(next(2))]"
            case 9: return "[\"size\": \(inner(&self)), \"name\": \(inner(&self))]"
            case 10: return "mix2(\(inner(&self)), \(inner(&self)))"
            default: return "load(\(inner(&self)))"
            }
        }

        mutating func views(_ names: [String], _ components: Int, _ depth: Int) -> String {
            var names = names
            var lines: [String] = []
            for _ in 0...next(3) {
                switch next(depth > 0 ? 9 : 3) {
                case 0, 1: lines.append("Text(str(\(value(names, 1)))).opacity(\(value(names, 1)))")
                case 2: lines.append("Text(str(\(pick(names)))).width(\(value(names, 1))).onTap { other = \(value(names, 1)) }")
                case 3: lines.append("if \(value(names, 1)) {\n\(views(names, components, depth - 1))\n} else {\n\(views(names, components, depth - 1))\n}")
                case 4: lines.append("for row, at in items {\n\(views(names + ["row", "at"], components, depth - 1))\n}")
                case 5: lines.append("VStack(spacing: \(value(names, 0))) {\n\(views(names, components, depth - 1))\n}.padding(\(value(names, 1)))")
                case 6:
                    lines.append("let v\(depth) = \(value(names, 2))")
                    names.append("v\(depth)")
                    lines.append("Text(str(v\(depth)))")
                default:
                    guard components > 0 else { continue }
                    let slot = next(3) == 0 ? " {\n\(views(names, 0, 0))\n}" : ""
                    let modifiers = pick(["", "", ".opacity(\(value(names, 1)))", ".padding(3).id(\"part\")"])
                    lines.append("Part\(next(components))(a: <<\(value(names, 2))>>, b: <<\(value(names, 1))>>)\(slot)\(modifiers)")
                }
            }
            return lines.isEmpty ? "Text(\"empty\")" : lines.joined(separator: "\n")
        }

        mutating func document() -> String {
            var source = ComponentArgumentTests.header + "func mix2(x, y) = x == nil ? y : [x, load(2), y, x]\n"
            for index in 0..<3 {
                source += "component Part\(index)(a, b = <<info(2)>>, c = <<a>>) {\n\(views(["a", "b", "c"], index, 2))\ncontent\n}\n"
            }
            return source + "VStack {\n\(views(["n"], 3, 2))\nPart2(a: <<\(value(["n"], 2))>>)\n}"
        }
    }

    static func separately(_ argument: String) -> String { "(random(1) < 2 ? \(argument) : nil)" }

    private struct Shown: Equatable {
        let kind: NodeKind
        let style: Style
        let children: [Shown]

        init(_ element: Element) {
            kind = element.kind
            var style = element.style.snapshot
            style.onTap = style.onTap == nil ? nil : 0
            self.style = style
            children = element.children.flatMap(Shown.unwrapped)
        }

        static func unwrapped(_ element: Element) -> [Shown] {
            element.kind == .bind ? element.children.flatMap(unwrapped) : [Shown(element)]
        }
    }

    func testRandomDocumentsShowTheSameWithAndWithoutSharedArguments() throws {
        var generator = Generator(state: 20_261_225)
        var bound = 0, compared = 0
        for _ in 0..<600 {
            let source = generator.document()
            let texts = [("", ""), ("(random(1) < 2 ? ", " : nil)")].map {
                source.replacingOccurrences(of: "<<", with: $0.0).replacingOccurrences(of: ">>", with: $0.1)
            }
            let results = texts.map { text in Result { try LoomCompiler.compile(text) } }
            guard case let .success(shared) = results[0], case let .success(plain) = results[1] else {
                if case .success = results[1] { XCTFail("no longer compiles\n\(texts[0])") }
                continue
            }
            compared += 1
            if binds(shared) > binds(plain) { bound += 1 }
            let runtimes = try [shared, plain].map { LoomRuntime(document: try Document(data: $0.encoded())) }
            func check(_ step: String) {
                for runtime in runtimes { _ = runtime.flush() }
                let shown = runtimes.map { Shown.unwrapped($0.root) }
                XCTAssertTrue(shown[0] == shown[1], "\(step)\n\(texts[0])")
            }
            check("opened")
            for (step, change) in [("n", Value.int(1)), ("flag", .bool(false)), ("items", .list([.int(4), .int(1), .int(2)])), ("other", .record(["size": .int(2)])), ("n", .null), ("items", .list([])), ("other", .int(3)), ("flag", .bool(true)), ("n", .int(6))] {
                for runtime in runtimes { runtime.set(step, change) }
                check("\(step) = \(change)")
                var taps = runtimes.map { runtime -> [(Element, Int32)] in
                    var found: [(Element, Int32)] = []
                    runtime.root.forEachDescendant { element in
                        if let action = element.style.onTap { found.append((element, action)) }
                    }
                    return found
                }
                guard taps[0].count == taps[1].count, let last = taps[0].indices.last else { continue }
                for index in runtimes.indices {
                    let (element, action) = taps[index].remove(at: last)
                    runtimes[index].perform(action: action, on: element)
                }
                check("tap after \(step)")
            }
        }
        XCTAssertGreaterThan(compared, 300)
        XCTAssertGreaterThan(bound, 200)
    }
}
