import XCTest
@testable import LoomCompiler
@testable import LoomCore

final class BranchBindingTests: XCTestCase {
    private struct Generator {
        var state: UInt64

        mutating func next(_ limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(limit))
        }

        mutating func pick(_ items: [String]) -> String { items[next(items.count)] }

        mutating func expression(_ names: [String], _ depth: Int) -> String {
            guard depth > 0 else { return next(3) > 0 ? pick(names) : pick(["0", "1", "2.5", "-3", "nil", "true", "\"s\"", "[]", "[4, 0]"]) }
            func inner(_ generator: inout Generator, _ more: [String] = []) -> String { generator.expression(names + more, depth - 1) }
            switch next(16) {
            case 0, 1: return "(\(inner(&self)) \(pick(["+", "-", "*", "/", "%"])) \(inner(&self)))"
            case 2: return "(\(inner(&self)) \(pick(["==", "!=", "<", ">="])) \(inner(&self)))"
            case 3, 4, 5: return "(\(inner(&self)) ? \(inner(&self)) : \(inner(&self)))"
            case 6, 7: return "(\(inner(&self)) \(pick(["&&", "||", "??"])) \(inner(&self)))"
            case 8: return "map(range(3), i\(depth) => \(inner(&self, ["i\(depth)"])))"
            case 9: return "reduce(range(3), \(inner(&self)), (t\(depth), i\(depth)) => \(inner(&self, ["t\(depth)", "i\(depth)"])))"
            case 10: return "count(filter([1, 0, 2], i\(depth) => \(inner(&self, ["i\(depth)"]))))"
            case 11: return "[\(inner(&self)), \(inner(&self))]"
            case 12: return "[\"x\": \(inner(&self))].x"
            case 13: return "[deep(\(inner(&self)))]"
            case 14: return "str(\(inner(&self)))"
            default: return "![\(inner(&self))][0]"
            }
        }

        mutating func result(_ names: [String], _ depth: Int) -> String {
            guard depth > 0 else { return expression(names, 2) }
            let test = next(2) == 0 ? pick(["a", "b"]) : expression(names, 1)
            if next(4) == 0 { return "\(test) \(pick(["&&", "||", "??"])) (\(result(names, depth - 1)))" }
            return "\(test) ? (\(result(names, depth - 1))) : (\(result(names, depth - 1)))"
        }

        mutating func function(_ index: Int) -> String {
            var names = ["a", "b"]
            var bindings = ""
            for binding in 0...next(4) {
                bindings += "    let v\(binding) = \(expression(names, 2))\n"
                names.append("v\(binding)")
            }
            let body = result(names, 1 + next(3))
            return "func moved\(index)(a, b) {\n\(bindings)    return \(body)\n}\nfunc eager\(index)(a, b) {\n\(bindings)    let last = \(body)\n    return last\n}\n"
        }
    }

    private static let arguments: [[Value]] = {
        let values: [Value] = [.null, .bool(false), .bool(true), .int(0), .int(3), .int(40), .int(Int.max), .double(-1.5), .string(""), .string("s"), .list([.int(2), .int(0)]), .record(["x": .int(1)])]
        return values.indices.map { [values[$0], values[($0 * 5 + 3) % values.count]] } + values.indices.map { [values[$0], values[($0 * 7 + 4) % values.count]] }
    }()

    private func functions(_ document: Document) throws -> [String: Int32] {
        let symbols = try XCTUnwrap(document.symbols).exprs.filter { $0.value.kind == .function }
        return Dictionary(uniqueKeysWithValues: symbols.map { ($0.value.name, $0.key) })
    }

    private func storesInBranch(_ code: [Instr]) -> Bool {
        var end = 0
        for (index, instruction) in code.enumerated() {
            switch instruction {
            case let .jumpIfFalse(target), let .shortCircuit(_, target), let .jump(target): end = max(end, Int(target))
            case .store where index < end: return true
            default: break
            }
        }
        return false
    }

    func testBindingsReadInOneBranchKeepEveryValue() throws {
        var generator = Generator(state: 20_261_224)
        let count = 300
        let source = "func deep(n) = n <= 0 ? 0 : 1 + deep(n - 1)\n" + (0..<count).map { generator.function($0) }.joined() + "VStack { Text(\"x\") }"
        let document = try LoomCompiler.compile(source)
        let indices = try functions(document)
        var moved = 0, kernels = 0, cheaper = 0
        for number in 0..<count {
            let pair = try ["moved", "eager"].map { try XCTUnwrap(indices["\($0)\(number)"]) }
            guard storesInBranch(document.exprs[Int(pair[0])].code) else { continue }
            moved += 1
            let program = document.exprs + pair.map { Expr(code: [.local(0), .local(1), .apply($0, 2)]) }
            let roots = [program.count - 2, program.count - 1]
            let built = [true, false].map { speculate in roots.map { Kernel.build($0, program, speculate: speculate) } }
            for tier in built {
                XCTAssertTrue(tier[0] != nil || tier[1] == nil, "function \(number) lost its kernel")
                if tier[0] != nil { kernels += 1 }
            }
            for arguments in Self.arguments {
                var steps = [0, 0]
                let expected = VM.eval(program[roots[1]], slots: [], locals: arguments, env: nil, program: program, work: &steps[1])
                let value = VM.eval(program[roots[0]], slots: [], locals: arguments, env: nil, program: program, work: &steps[0])
                XCTAssertTrue(ShortCircuitTests.same(value, expected), "function \(number) \(arguments): \(value) instead of \(expected)")
                XCTAssertLessThan(steps[0], steps[1])
                if steps[0] + 2 < steps[1] { cheaper += 1 }
                for case let kernel? in built.map({ $0[0] }) {
                    var spent = 0
                    guard let value = kernel.run([], ValueBuffer(arguments), nil, program, &spent) else { continue }
                    XCTAssertTrue(ShortCircuitTests.same(value, expected), "kernel of function \(number) \(arguments): \(value) instead of \(expected)")
                }
            }
        }
        XCTAssertGreaterThan(moved, 60)
        XCTAssertGreaterThan(kernels, 60)
        XCTAssertGreaterThan(cheaper, 300)
        XCTAssertEqual(try Document(data: document.encoded()).exprs.map(\.code), document.exprs.map(\.code))
    }

    private func texts(_ element: Element) -> [String] {
        (element.kind == .text ? [element.style.text] : []) + element.children.flatMap(texts)
    }

    private func calls(_ body: String, name: String) throws -> (text: String, calls: Int) {
        let source = """
        state name = "\(name)"
        state items = [1, 2, 3]
        func fact(k) = k <= 1 ? 1 : k * fact(k - 1)
        func label() {
            \(body)
        }
        Text("\\(label())")
        """
        let document = try LoomCompiler.compile(source)
        let profiler = LoomProfiler()
        let shown = texts(LoomRuntime(document: document, profiler: profiler).root)
        XCTAssertEqual(texts(LoomRuntime(document: try Document(data: document.encoded())).root), shown)
        return (shown.joined(), profiler.report(document).rows.first { $0.name == "fact" }?.calls ?? 0)
    }

    func testABindingIsEvaluatedOnlyInTheBranchThatReadsIt() throws {
        let cases: [(body: String, text: String, unread: Int, read: Int)] = [
            ("let total = fact(6)\nreturn name != \"\" ? name : total", "720", 0, 6),
            ("let total = fact(6)\nreturn name == \"\" ? total + total : name", "1440", 0, 6),
            ("let total = fact(6)\nreturn name != \"\" ? name : count(items) == 0 ? 0 : total > 1 ? total : 1", "720", 0, 6),
            ("let part = fact(3)\nlet total = part * fact(4)\nreturn name != \"\" ? name : total + part", "150", 0, 7),
            ("let total = fact(6)\nreturn name != \"\" ? name : map(items, x => x + total)", "[721, 722, 723]", 0, 6),
            ("let total = fact(6)\nreturn name == \"\" && (total > 3 && total < 1000)", "true", 0, 6),
            ("let total = fact(6)\nreturn total > 1000 ? 0 : name != \"\" ? name : total", "720", 6, 6),
            ("let total = fact(6)\nreturn name != \"\" ? [name, total][0] : total", "720", 0, 6),
            ("let total = fact(6)\nreturn name != \"\" ? str(total) : total + 1", "721", 6, 6),
            ("let total = fact(6)\nlet next = total + 1\nreturn next > 1000 ? 0 : name != \"\" ? name : total", "720", 6, 6),
        ]
        for item in cases {
            let read = try calls(item.body, name: "")
            XCTAssertEqual(read.text, item.text, item.body)
            XCTAssertEqual(read.calls, item.read, item.body)
            XCTAssertEqual(try calls(item.body, name: "n").calls, item.unread, item.body)
        }
    }

    func testAnUnreadBindingOverTheStepLimitDoesNotLoseTheResult() throws {
        let document = try LoomCompiler.compile("state name = \"n\"\nfunc label() {\n    let total = count(filter(range(90000), x => x % 2 == 0))\n    return name != \"\" ? name : total\n}\nText(label())")
        let label = Expr(code: [.apply(try XCTUnwrap(functions(document)["label"]), 0)])
        XCTAssertEqual(VM.eval(label, slots: [.string("n")], locals: [], env: nil, program: document.exprs), .string("n"))
        XCTAssertEqual(VM.eval(label, slots: [.string("")], locals: [], env: nil, program: document.exprs), .null)
    }

    func testProblemsInAnUnreadBindingAreStillReported() {
        for (binding, message) in [("let total: int = \"text\"", "int"), ("let total = missing + 1", "missing"), ("let total = fact(1, 2)", "fact")] {
            let source = "state name = \"n\"\nfunc fact(k: int) -> int = k\nfunc label() -> string {\n    \(binding)\n    return name != \"\" ? name : str(total)\n}\nText(label())"
            XCTAssertThrowsError(try LoomCompiler.compile(source), binding) { error in
                guard let error = error as? CompileError else { return XCTFail("\(error)") }
                XCTAssertEqual(error.line, 4, "\(error)")
                XCTAssertTrue(error.message.contains(message), "\(error)")
            }
        }
    }

    func testAKernelNeverReadsABindingFromTheBranchNotTaken() {
        let add = Expr(code: [.local(1), .local(2), .binary(.add)])
        let ternary: [Instr] = [.frame(2), .local(0), .jumpIfFalse(7), .push(.int(5)), .store(1), .push(.int(1)), .jump(8), .push(.int(2))]
        let shortCircuit: [Instr] = [.frame(2), .local(0), .shortCircuit(.and, 6), .push(.int(5)), .store(1), .push(.int(1))]
        for (branches, kept) in [(ternary, true), (shortCircuit, true), (ternary, false), (shortCircuit, false)] {
            for tail in [[.local(1), .binary(.add)], [.push(.list([.int(3)])), .each(.map, 0, 2), .makeList(2)]] as [[Instr]] {
                let program = [add, Expr(code: kept ? branches : branches + tail), Expr(code: [.local(0), .apply(1, 1)])]
                for speculate in [true, false] {
                    let kernel = Kernel.build(2, program, speculate: speculate)
                    XCTAssertEqual(kernel != nil, kept)
                    for flag in [true, false] {
                        var steps = 0
                        guard let value = kernel?.run([], ValueBuffer([.bool(flag)]), nil, program, &steps) else { continue }
                        XCTAssertEqual(value, VM.eval(program[2], slots: [], locals: [.bool(flag)], env: nil, program: program))
                    }
                }
            }
        }
    }
}
