import XCTest
@testable import LoomCompiler
@testable import LoomCore

final class SharedCallTests: XCTestCase {
    private final class Words: LoomEnvironment, LoomSeedObserver {
        var asked = 0
        var seeds: [Int] = []
        var suffix = ""

        func localized(_ key: String) -> String {
            asked += 1
            return key + suffix
        }

        func seed(_ value: Int) { seeds.append(value) }
    }

    private func texts(_ element: Element) -> [String] {
        (element.kind == .text ? [element.style.text] : []) + element.children.flatMap(texts)
    }

    private func runtime(_ source: String, _ words: Words, _ state: [String: Value] = [:], trust: LoomTrust = .app) throws -> LoomRuntime {
        LoomRuntime(document: try LoomCompiler.compile(source), environment: words, initialState: state, trust: trust)
    }

    private let names: Value = .list(["a", "b", "c"].map { .string($0) })

    private let list = """
    state items = []
    state n = 0
    state open = false
    func names() = map(items, x => l10n(x) + str(n))
    func first3() = slice(names(), 0, 3)
    VStack {
        Text(str(count(names())))
        if count(names()) > 0 { Text(join(names(), ",")) }
        for i in range(3) key i { Text(first3()[i] ?? "") }
        for name in first3() key name { HStack { Text(name) } }
    }
    """

    func testAFunctionCalledSeveralTimesRunsOnceInAnUpdate() throws {
        let words = Words()
        let runtime = try runtime(list, words, ["items": names])
        XCTAssertEqual(texts(runtime.root), ["3", "a0,b0,c0", "a0", "b0", "c0", "a0", "b0", "c0"])
        XCTAssertEqual(words.asked, 3)
        for n in 1...40 {
            words.asked = 0
            runtime.set("n", .int(n))
            _ = runtime.flush()
            XCTAssertEqual(texts(runtime.root), ["3", "a\(n),b\(n),c\(n)", "a\(n)", "b\(n)", "c\(n)", "a\(n)", "b\(n)", "c\(n)"])
            XCTAssertEqual(words.asked, 3, "update \(n)")
        }
    }

    func testAChangedLanguageReachesEveryCall() throws {
        let words = Words()
        let runtime = try runtime(list, words, ["items": names])
        words.suffix = "!"
        words.asked = 0
        runtime.refreshEnvironment()
        _ = runtime.flush()
        XCTAssertEqual(texts(runtime.root), ["3", "a!0,b!0,c!0", "a!0", "b!0", "c!0", "a!0", "b!0", "c!0"])
        XCTAssertEqual(words.asked, 3)
    }

    func testAFunctionInAClosedBranchDoesNotRun() throws {
        let words = Words()
        let runtime = try runtime("""
        state items = []
        state open = false
        func names() = map(items, x => l10n(x))
        VStack {
            Text(open ? join(names(), ",") : "closed")
            if open { Text(str(count(names()))) }
        }
        """, words, ["items": names])
        XCTAssertEqual(words.asked, 0)
        XCTAssertEqual(texts(runtime.root), ["closed"])
        runtime.set("open", .bool(true))
        _ = runtime.flush()
        XCTAssertEqual(texts(runtime.root), ["a,b,c", "3"])
        XCTAssertEqual(words.asked, 3)
    }

    func testAnActionSeesItsOwnChanges() throws {
        let words = Words()
        let runtime = try runtime("""
        state items = []
        state seen = []
        func size() = count(filter(items, x => l10n(x) != "b"))
        on add(x) {
            seen.append(size() + size())
            items.append(x)
            seen.append(size() + size())
            items = []
            seen.append(size() + size())
        }
        on loop() { for x in ["d", "b", "e"] { items.append(x); seen.append(size() + size()) } }
        Text(join(map(seen, x => str(x)), ","))
        """, words, ["items": names])
        XCTAssertTrue(runtime.handle("add", [.string("d")]))
        _ = runtime.flush()
        XCTAssertEqual(texts(runtime.root), ["4,6,0"])
        XCTAssertEqual(words.asked, 3 + 4)
        for _ in 0..<8 {
            runtime.set("items", .list([]))
            runtime.set("seen", .list([]))
            XCTAssertTrue(runtime.handle("loop"))
            _ = runtime.flush()
            XCTAssertEqual(texts(runtime.root), ["2,2,4"])
        }
    }

    func testAFunctionWithASeedRunsForEveryCall() throws {
        let words = Words()
        let runtime = try runtime("""
        state n = 0
        func ids() = map(range(4), x => uuid(x))
        VStack { Text(join(ids(), ",") + str(n)); Text(join(ids(), ",") + str(n)) }
        """, words)
        XCTAssertEqual(texts(runtime.root).count, 2)
        XCTAssertEqual(words.seeds, [0, 1, 2, 3, 0, 1, 2, 3])
    }

    func testTheStepLimitEndsAnExpressionWhereItDidBefore() throws {
        func source(_ calls: Int) -> String {
            """
            state n = 0
            func big() = count(filter(range(20000), x => x % 7 == n))
            VStack { Text(str([\((0..<calls).map { "big() + \($0)" }.joined(separator: ", "))])) }
            """
        }
        var shown = Set<Bool>()
        for calls in [2, 20, 200] {
            let document = try LoomCompiler.compile(source(calls))
            let index = try XCTUnwrap(document.exprs.indices.max { document.exprs[$0].code.count < document.exprs[$1].code.count })
            var steps = 0
            let expected = VM.eval(document.exprs[index], slots: [.int(0)], locals: .empty, env: nil, program: document.exprs, work: &steps, allowance: LoomRuntimeLimits.appExpressionSteps)
            let runtime = LoomRuntime(document: document, trust: .app)
            XCTAssertEqual(texts(runtime.root), [expected.asString ?? ""], "\(calls) calls")
            shown.insert(expected.asString != nil)
        }
        XCTAssertEqual(shown, [true, false])
    }

    func testRandomChangesMatchAFreshRuntimeAndTheInterpreter() throws {
        let source = """
        state items = []
        state n = 0
        state open = false
        func picked() = filter(items, x => x % 3 != n % 3)
        func ordered() = sortBy(picked(), x => 0 - x)
        func total() = sum(map(ordered(), x => x + count(picked())))
        func deep() = any(items, x => contains(picked(), x) && total() > x)
        on go(k) { for i in range(3) { items.append(k + i + count(picked())); n = n + total() % 5 } }
        VStack {
            Text(str(total()) + str(count(ordered())))
            if open { for x in ordered() key x { Text(str(x + total())) } } else { Text(deep() ? "yes" : "no") }
            for i in range(4) key i { if count(picked()) > i { Text(str(picked()[i]) + str(deep())) } }
        }
        """
        let document = try LoomCompiler.compile(source)
        var seed: UInt64 = 7
        func below(_ limit: Int) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int(seed >> 33) % limit
        }
        for _ in 0..<20 {
            let runtime = LoomRuntime(document: document, trust: .app)
            for step in 0..<50 {
                switch below(4) {
                case 0: runtime.set("items", .list((0..<below(9)).map { .int($0 * 5 + below(5)) }))
                case 1: runtime.set("n", .int(below(6)))
                case 2: runtime.set("open", .bool(below(2) == 0))
                default: _ = runtime.handle("go", [.int(100 * (step + 1))])
                }
                _ = runtime.flush()
                var state: [String: Value] = [:]
                for name in ["items", "n", "open"] { state[name] = try XCTUnwrap(runtime.value(of: name)) }
                XCTAssertEqual(texts(runtime.root), texts(LoomRuntime(document: document, initialState: state, trust: .untrusted).root), "step \(step)")
            }
        }
    }
}
