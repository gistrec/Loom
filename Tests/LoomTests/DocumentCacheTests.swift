import XCTest
@testable import LoomCompiler
@testable import LoomCore

final class DocumentCacheTests: XCTestCase {
    static let source = """
    state items = map(range(48), i => ["v": i, "name": "row \\(i)", "on": i % 2 == 0])
    state k = 3
    state title = "Rows"
    func label(item, k) = item.on ? "\\(item.name) on \\(item.v * k + 1)" : "\\(item.name) off"
    func width(item, i, k) = [10 + k, 20 - i % 4][item.v % 3 == 0 ? 0 : 1]
    func fade(item, k) = ["full": 1, "dim": 0.5 + k * 0.01][item.v % 5 == 0 ? "full" : "dim"]
    on bump() { k = k + 1 }
    on rename(t) { title = t }
    VStack(spacing: 2) {
        Text(title).font(size: 15)
        for item, i in items {
            HStack(spacing: 4) {
                Text(label(item, k))
                Rect().frame(width: width(item, i, k), height: 4).opacity(fade(item, k))
            }
        }
    }
    """

    private var savedLimits: (documents: Int, bytes: Int, enabled: Bool)!

    override func setUp() {
        super.setUp()
        savedLimits = (LoomDocumentCache.documentLimit, LoomDocumentCache.byteLimit, LoomDocumentCache.isEnabled)
        LoomDocumentCache.purge()
        LoomDocumentCache.isEnabled = true
    }

    override func tearDown() {
        LoomDocumentCache.purge()
        LoomDocumentCache.documentLimit = savedLimits.documents
        LoomDocumentCache.byteLimit = savedLimits.bytes
        LoomDocumentCache.isEnabled = savedLimits.enabled
        super.tearDown()
    }

    private func document(_ source: String = DocumentCacheTests.source) throws -> Document {
        try Document(data: LoomCompiler.compile(source).encoded())
    }

    private struct Snapshot: Equatable {
        var nodes: [Int32] = []
        var values: [String] = []
        var styles: [Style] = []
        var frames: [CGRect] = []
    }

    private func snapshot(_ runtime: LoomRuntime) -> Snapshot {
        LayoutEngine(measurer: FixedMeasurer()).layout(runtime.root, in: CGSize(width: 320, height: 4000))
        var result = Snapshot()
        runtime.root.forEachDescendant {
            _ = $0.alignCode
            result.nodes.append($0.node)
            result.values.append("\($0.values)")
            result.styles.append($0.storedStyle)
            result.frames.append($0.frame)
        }
        return result
    }

    private func run(_ runtime: LoomRuntime, _ steps: [(String, [Value])]) -> [Snapshot] {
        _ = runtime.flush()
        var out = [snapshot(runtime)]
        for (event, args) in steps {
            _ = runtime.handle(event, args)
            _ = runtime.flush()
            out.append(snapshot(runtime))
        }
        return out
    }

    private let steps: [(String, [Value])] = [("bump", []), ("rename", [.string("Renamed")]), ("bump", []), ("bump", [])]

    func testDisablingCacheRejectsAnInFlightPreparation() throws {
        let doc = try document()
        let owner = doc.cacheIdentity
        let pending = LoomPreparedDocument(doc, key: ObjectIdentifier(owner))
        LoomDocumentCache.isEnabled = false
        XCTAssertNil(LoomDocumentCache.registry.register(pending, owner: owner))
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 0)
        XCTAssertEqual(LoomDocumentCache.statistics.bytes, 0)
        LoomDocumentCache.isEnabled = true
        let fresh = try XCTUnwrap(LoomDocumentCache.prepared(doc))
        XCTAssertFalse(fresh === pending)
    }

    func testLaterRuntimesOfADocumentAdoptItsCompiledKernels() throws {
        let doc = try document()
        let first = LoomRuntime(document: doc, trust: .app)
        _ = first.flush()
        XCTAssertEqual(first.adoptedKernels, 0)
        XCTAssertGreaterThan(first.compiledKernelCount, 0)
        let compiled = LoomDocumentCache.statistics
        XCTAssertEqual(compiled.documents, 1)
        XCTAssertGreaterThan(compiled.kernels, 0)
        XCTAssertGreaterThan(compiled.bytes, 0)

        let second = LoomRuntime(document: doc, trust: .app)
        _ = second.flush()
        XCTAssertEqual(second.adoptedKernels, compiled.kernels)
        let after = LoomDocumentCache.statistics
        XCTAssertEqual(after.kernels, compiled.kernels)
        XCTAssertEqual(after.misses, compiled.misses)
        XCTAssertEqual(after.hits - compiled.hits, second.adoptedKernels)
        XCTAssertEqual(after.documents, 1)
    }

    func testAdoptedKernelsGiveTheSameStatesAndOutputAsAnUnsharedRuntime() throws {
        let doc = try document()
        LoomDocumentCache.isEnabled = false
        let reference = run(LoomRuntime(document: doc, trust: .app), steps)
        LoomDocumentCache.isEnabled = true
        let warm = LoomRuntime(document: doc, trust: .app)
        let first = run(warm, steps)
        let adopting = LoomRuntime(document: doc, trust: .app)
        let second = run(adopting, steps)
        XCTAssertGreaterThan(adopting.adoptedKernels, 0)
        XCTAssertEqual(first, reference)
        XCTAssertEqual(second, reference)
        XCTAssertEqual(adopting.slots, warm.slots)
        for trust in [LoomTrust.untrusted, .user] {
            LoomDocumentCache.isEnabled = false
            let plainRuntime = LoomRuntime(document: doc, trust: trust)
            let plain = run(plainRuntime, steps)
            LoomDocumentCache.isEnabled = true
            let sharedRuntime = LoomRuntime(document: doc, trust: trust)
            XCTAssertEqual(run(sharedRuntime, steps), plain, "\(trust)")
            XCTAssertEqual(sharedRuntime.adoptedKernels, 0, "\(trust) runtimes keep the interpreter's warm-up and its step metering")
            XCTAssertEqual(sharedRuntime.stats.evaluations, plainRuntime.stats.evaluations, "\(trust)")
        }
    }

    private static let guessed = """
    state items = []
    state k = 1
    Text(str(sum(map(items, x => x.v * k))))
    """

    private static let numbers: [String: Value] = ["items": .list([["v": 1], ["v": 2]])]
    private static let texts: [String: Value] = ["items": .list([["v": "1"], ["v": "2"]])]

    private func texts(_ runtime: LoomRuntime, updates: Int) -> [String] {
        _ = runtime.flush()
        var out: [String] = []
        for k in 0...updates {
            if k > 0 {
                runtime.set("k", .int(k + 1))
                _ = runtime.flush()
            }
            var text = runtime.root.style.text
            runtime.root.forEachDescendant { text += $0.style.text }
            out.append(text)
        }
        return out
    }

    private func kernelsTakenFromCache(_ document: Document, _ state: [String: Value], updates: Int) -> Int {
        let hits = LoomDocumentCache.statistics.hits
        let runtime = LoomRuntime(document: document, initialState: state, trust: .app)
        _ = texts(runtime, updates: updates)
        return LoomDocumentCache.statistics.hits - hits
    }

    func testALaterViewLeavesAWrongGuessAfterOneMiss() throws {
        let doc = try document(DocumentCacheTests.guessed)
        _ = texts(LoomRuntime(document: doc, initialState: DocumentCacheTests.texts, trust: .app), updates: 12)
        XCTAssertEqual(LoomDocumentCache.statistics.kernels, 2)
        XCTAssertEqual(kernelsTakenFromCache(doc, DocumentCacheTests.texts, updates: 0), 2)
    }

    func testALaterViewKeepsAGuessThatHolds() throws {
        let doc = try document(DocumentCacheTests.guessed)
        _ = texts(LoomRuntime(document: doc, initialState: DocumentCacheTests.texts, trust: .app), updates: 12)
        XCTAssertEqual(LoomDocumentCache.statistics.kernels, 2)
        XCTAssertEqual(kernelsTakenFromCache(doc, DocumentCacheTests.numbers, updates: 20), 1)
    }

    func testViewsOnManyThreadsLeaveAWrongGuessWithTheSameOutput() throws {
        let doc = try document(DocumentCacheTests.guessed)
        LoomDocumentCache.isEnabled = false
        let wrong = texts(LoomRuntime(document: doc, initialState: DocumentCacheTests.texts, trust: .app), updates: 12)
        let right = texts(LoomRuntime(document: doc, initialState: DocumentCacheTests.numbers, trust: .app), updates: 12)
        XCTAssertEqual(right, (1...13).map { String(3 * $0) })
        LoomDocumentCache.isEnabled = true
        let lock = NSLock()
        var results: [Int: [[String]]] = [:]
        DispatchQueue.concurrentPerform(iterations: 8) { index in
            var views: [[String]] = []
            for _ in 0..<4 {
                let state = index % 2 == 0 ? DocumentCacheTests.texts : DocumentCacheTests.numbers
                views.append(self.texts(LoomRuntime(document: doc, initialState: state, trust: .app), updates: 12))
            }
            lock.lock()
            results[index] = views
            lock.unlock()
        }
        XCTAssertEqual(results.count, 8)
        for (index, views) in results {
            for view in views { XCTAssertEqual(view, index % 2 == 0 ? wrong : right) }
        }
        XCTAssertEqual(LoomDocumentCache.statistics.kernels, 2)
    }

    func testDocumentsCompiledSeparatelyDoNotShare() throws {
        let a = try document()
        let b = try document()
        _ = LoomRuntime(document: a, trust: .app).flush()
        let other = LoomRuntime(document: b, trust: .app)
        _ = other.flush()
        XCTAssertEqual(other.adoptedKernels, 0)
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 2)
    }

    func testAChangedDocumentIsANewEntry() throws {
        let doc = try document()
        _ = LoomRuntime(document: doc, trust: .app).flush()
        var edited = doc
        edited.exprs = try document(DocumentCacheTests.source.replacingOccurrences(of: "item.v * k + 1", with: "item.v * k + 2")).exprs
        let reloaded = LoomRuntime(document: edited, trust: .app)
        _ = reloaded.flush()
        XCTAssertEqual(reloaded.adoptedKernels, 0)
        var texts: [String] = []
        reloaded.root.forEachDescendant { texts.append("\($0.values)") }
        XCTAssertTrue(texts.contains { $0.contains("row 2 on 8") })
        var renamed = doc
        renamed.title = "Other"
        let copy = LoomRuntime(document: renamed, trust: .app)
        _ = copy.flush()
        XCTAssertGreaterThan(copy.adoptedKernels, 0)
    }

    func testReleasedDocumentsLeaveTheCache() throws {
        do {
            let doc = try document()
            _ = LoomRuntime(document: doc, trust: .app).flush()
        }
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 1)
        let kept = try document()
        _ = LoomRuntime(document: kept, trust: .app).flush()
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 1)
    }

    func testTheLeastRecentlyUsedDocumentIsEvicted() throws {
        LoomDocumentCache.documentLimit = 2
        let evictions = LoomDocumentCache.statistics.evictions
        let docs = try (0..<3).map { _ in try document() }
        for doc in docs.prefix(2) { _ = LoomRuntime(document: doc, trust: .app).flush() }
        _ = LoomRuntime(document: docs[0], trust: .app).flush()
        _ = LoomRuntime(document: docs[2], trust: .app).flush()
        let stats = LoomDocumentCache.statistics
        XCTAssertEqual(stats.documents, 2)
        XCTAssertEqual(stats.evictions - evictions, 1)
        let evicted = LoomRuntime(document: docs[1], trust: .app)
        _ = evicted.flush()
        XCTAssertEqual(evicted.adoptedKernels, 0)
        let kept = LoomRuntime(document: docs[2], trust: .app)
        _ = kept.flush()
        XCTAssertGreaterThan(kept.adoptedKernels, 0)
    }

    func testOversizedDocumentRespectsByteLimit() throws {
        let doc = try document()
        for limit in [0, 256] {
            LoomDocumentCache.purge()
            LoomDocumentCache.byteLimit = limit
            let runtime = LoomRuntime(document: doc, trust: .app)
            _ = runtime.flush()
            XCTAssertGreaterThan(runtime.compiledKernelCount, 0)
            XCTAssertLessThanOrEqual(LoomDocumentCache.statistics.bytes, limit)
        }
    }

    func testOversizedDocumentPreservesSmallerEntry() throws {
        LoomDocumentCache.byteLimit = 512
        let small = try document("Rect()")
        let cached = try XCTUnwrap(LoomDocumentCache.prepared(small))
        let runtime = LoomRuntime(document: try document(), trust: .app)
        _ = runtime.flush()
        XCTAssertGreaterThan(runtime.compiledKernelCount, 0)
        XCTAssertTrue(LoomDocumentCache.prepared(small) === cached)
    }

    func testTheByteLimitBoundsTheCache() throws {
        let docs = try (0..<3).map { _ in try document() }
        _ = LoomRuntime(document: docs[0], trust: .app).flush()
        let one = LoomDocumentCache.statistics.bytes
        XCTAssertGreaterThan(one, 0)
        LoomDocumentCache.byteLimit = one
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 1)
        LoomDocumentCache.byteLimit = one - 1
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 0)
        XCTAssertEqual(LoomDocumentCache.statistics.bytes, 0)

        let limit = one + one / 2
        LoomDocumentCache.byteLimit = limit
        for doc in docs { _ = LoomRuntime(document: doc, trust: .app).flush() }
        let stats = LoomDocumentCache.statistics
        XCTAssertLessThanOrEqual(stats.bytes, limit)
        XCTAssertEqual(stats.documents, 1)
        LoomDocumentCache.purge()
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 0)
        XCTAssertEqual(LoomDocumentCache.statistics.bytes, 0)
    }

    private static let loop = """
    state tags = [1, 2, 3, 4]
    state recs = map(range(4), i => ["x": i])
    state out = 0
    on step(from) { var sum = from; for i in range(4) { sum = sum + tags[i]; recs[i] = ["x": recs[i].x + 1] }; out = sum }
    on count(n) { var k = 0; for i in range(n) { k += 1; recs[i % 4] = ["x": k] }; out = k }
    Text(str(out))
    """

    private func view(_ document: Document, _ state: [String: Value] = [:], interpreted: Bool = false) -> LoomRuntime {
        let runtime = LoomRuntime(document: document, initialState: state, trust: .app)
        runtime.compiledTiers = !interpreted
        _ = runtime.flush()
        return runtime
    }

    private func texts(_ runtime: LoomRuntime, _ calls: [(String, Value)]) -> [String] {
        calls.map { name, value in
            runtime.handle(name, [value])
            return runtime.slots.map { "\($0)" }.joined(separator: " ")
        }
    }

    private func warmed(_ state: [String: Value] = [:]) throws -> Document {
        let doc = try document(DocumentCacheTests.loop)
        let first = view(doc, state)
        _ = texts(first, DocumentCacheTests.calls)
        XCTAssertEqual(first.loopKernels.count, 1)
        return doc
    }

    private static let calls = [(String, Value)](repeating: ("step", .int(1)), count: 12)

    func testALaterViewTakesTheLoopKernelsOfAnEarlierOne() throws {
        let doc = try warmed()
        let later = view(doc), slow = view(doc, interpreted: true)
        for round in 0..<12 {
            XCTAssertEqual(texts(later, [("step", .int(round))]), texts(slow, [("step", .int(round))]), "round \(round)")
            XCTAssertEqual(later.loopKernels.count, 1, "round \(round)")
        }
        XCTAssertEqual(later.loopKernels.values.first?.runs, 12)
        XCTAssertEqual(later.loopKernels.values.first?.deopts, 0)
        XCTAssertTrue(slow.loopKernels.isEmpty)
    }

    func testALoopKernelIsNotTakenForLocalsOfAnotherKind() throws {
        let doc = try warmed()
        let later = view(doc), slow = view(doc, interpreted: true)
        let first = [("step", Value.string("t"))]
        XCTAssertEqual(texts(later, first), texts(slow, first))
        XCTAssertTrue(later.loopKernels.isEmpty)
        let mixed = (0..<20).map { ("step", $0 % 2 == 0 ? Value.string("t") : .int($0)) }
        XCTAssertEqual(texts(later, mixed), texts(slow, mixed))
    }

    func testViewsAfterAWrongGuessTakeTheLoopKernelWithoutGuesses() throws {
        let state: [String: Value] = ["tags": [1, "a", 2.5, .null]]
        let doc = try warmed()
        let wrong = view(doc, state), slow = view(doc, state, interpreted: true)
        XCTAssertEqual(texts(wrong, DocumentCacheTests.calls), texts(slow, DocumentCacheTests.calls))
        let later = view(doc, state), again = view(doc, state, interpreted: true)
        XCTAssertEqual(texts(later, DocumentCacheTests.calls), texts(again, DocumentCacheTests.calls))
        XCTAssertEqual(later.loopKernels.values.first?.runs, 12)
        XCTAssertEqual(later.loopKernels.values.first?.deopts, 0)
    }

    func testATakenLoopKernelStopsAtTheActionStepLimit() throws {
        let doc = try document(DocumentCacheTests.loop)
        _ = texts(view(doc), [("count", .int(20))])
        for n in [30_000, 12_000, 13_000] {
            let later = view(doc), slow = view(doc, interpreted: true)
            XCTAssertEqual(texts(later, [("count", .int(n))]), texts(slow, [("count", .int(n))]), "\(n)")
            XCTAssertEqual(later.lastActionError, slow.lastActionError, "\(n)")
            XCTAssertEqual(later.loopKernels.count, 1, "\(n)")
        }
    }

    func testEditedActionsDoNotTakeLoopKernelsOfTheOldOnes() throws {
        let doc = try warmed()
        var edited = doc
        edited.actions = try document(DocumentCacheTests.loop.replacingOccurrences(of: "sum + tags[i]", with: "tags[i] + sum")).actions
        let reloaded = view(edited)
        _ = texts(reloaded, [("step", .int(1))])
        XCTAssertTrue(reloaded.loopKernels.isEmpty)
    }

    func testEvictionDropsLoopKernels() throws {
        let doc = try warmed()
        let filled = LoomDocumentCache.statistics.bytes
        XCTAssertGreaterThan(filled, 1_000)
        LoomDocumentCache.byteLimit = filled - 1
        XCTAssertEqual(LoomDocumentCache.statistics.bytes, 0)
        let later = view(doc)
        _ = texts(later, [("step", .int(1))])
        XCTAssertTrue(later.loopKernels.isEmpty)
    }

    func testViewsOnManyThreadsShareLoopKernels() throws {
        let doc = try document(DocumentCacheTests.loop)
        let state: [String: Value] = ["tags": [1, "a", 2.5, .null]]
        let numbers = texts(view(doc, interpreted: true), DocumentCacheTests.calls)
        let mixed = texts(view(doc, state, interpreted: true), DocumentCacheTests.calls)
        let lock = NSLock()
        var results: [Int: [[String]]] = [:]
        DispatchQueue.concurrentPerform(iterations: 8) { index in
            let views = (0..<4).map { _ in self.texts(self.view(doc, index % 2 == 0 ? [:] : state), DocumentCacheTests.calls) }
            lock.lock()
            results[index] = views
            lock.unlock()
        }
        XCTAssertEqual(results.count, 8)
        for (index, views) in results {
            for texts in views { XCTAssertEqual(texts, index % 2 == 0 ? numbers : mixed) }
        }
    }

    func testAClosedViewLeavesItsFusedExpressionsToLaterOnes() throws {
        let doc = try document()
        LoomDocumentCache.isEnabled = false
        let reference = run(view(doc, interpreted: true), steps)
        LoomDocumentCache.isEnabled = true
        var sizes: [Int] = []
        for _ in 0..<3 {
            var open: LoomRuntime? = view(doc, interpreted: true)
            XCTAssertEqual(run(open!, steps), reference)
            sizes.append(LoomDocumentCache.statistics.bytes)
            open = nil
            sizes.append(LoomDocumentCache.statistics.bytes)
        }
        XCTAssertGreaterThan(sizes[1], sizes[0])
        XCTAssertEqual(Set(sizes[1...]).count, 1)
        LoomDocumentCache.byteLimit = sizes[1] - 1
        XCTAssertEqual(LoomDocumentCache.statistics.bytes, 0)
        LoomDocumentCache.byteLimit = sizes[1]
        _ = run(view(doc, interpreted: true), steps)
        XCTAssertEqual(LoomDocumentCache.statistics.bytes, sizes[1])
        LoomDocumentCache.purge()
        LoomDocumentCache.byteLimit = sizes[1] - 1
        _ = run(view(doc, interpreted: true), steps)
        XCTAssertEqual(LoomDocumentCache.statistics.bytes, sizes[0])
    }

    func testUntrustedViewsLeaveNoFusedExpressions() throws {
        let doc = try document()
        for trust in [LoomTrust.untrusted, .user] {
            _ = run(LoomRuntime(document: doc, trust: trust), steps)
            XCTAssertEqual(LoomDocumentCache.statistics.bytes, LoomPreparedDocument.entryBytes, "\(trust)")
        }
    }

    func testDisabledCacheSharesNothing() throws {
        let doc = try document()
        _ = LoomRuntime(document: doc, trust: .app).flush()
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 1)
        LoomDocumentCache.isEnabled = false
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 0)
        XCTAssertEqual(LoomDocumentCache.statistics.bytes, 0)
        _ = LoomRuntime(document: doc, trust: .app).flush()
        let second = LoomRuntime(document: doc, trust: .app)
        _ = second.flush()
        XCTAssertEqual(second.adoptedKernels, 0)
        XCTAssertEqual(LoomDocumentCache.statistics.documents, 0)
    }

    func testThreadsShareOneEntryAndGetTheirOwnKernels() throws {
        let doc = try document()
        let compiles = doc.exprs.indices.filter { doc.exprs[$0].compiles }
        XCTAssertFalse(compiles.isEmpty)
        let lock = NSLock()
        var prepared: [ObjectIdentifier] = []
        var kernels: [[Kernel?]] = []
        DispatchQueue.concurrentPerform(iterations: 8) { _ in
            guard let shared = LoomDocumentCache.prepared(doc) else { return }
            let built = compiles.map { shared.kernel($0, doc.exprs, speculate: true) }
            lock.lock()
            prepared.append(ObjectIdentifier(shared))
            kernels.append(built)
            lock.unlock()
        }
        XCTAssertEqual(prepared.count, 8)
        XCTAssertEqual(Set(prepared).count, 1)
        for (j, i) in compiles.enumerated() {
            let ids = kernels.compactMap { $0[j].map(ObjectIdentifier.init) }
            XCTAssertEqual(ids.count, kernels.count, "expr \(i)")
            XCTAssertEqual(Set(ids).count, ids.count, "expr \(i) handed one kernel object to two threads")
        }
        let stats = LoomDocumentCache.statistics
        XCTAssertEqual(stats.documents, 1)
        XCTAssertEqual(stats.kernels + stats.failedKernels, compiles.count)
    }
}
