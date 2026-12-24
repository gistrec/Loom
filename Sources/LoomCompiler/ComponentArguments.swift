import LoomCore

struct ArgumentReads {
    enum Certainty: Int, Comparable {
        case never, unlessOverridden, always

        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    var certainty = Certainty.never
    var count = 0

    mutating func add(_ certainty: Certainty, _ count: Int) {
        self.certainty = max(self.certainty, certainty)
        self.count = min(Self.countLimit, self.count + count)
    }

    static let countLimit = 64
}

struct ComponentReads {
    var parameters: [ArgumentReads] = []
    var slots: [String: ArgumentReads.Certainty] = [:]

    mutating func noteSlot(_ name: String, _ certainty: ArgumentReads.Certainty) {
        slots[name] = max(slots[name] ?? .never, certainty)
    }
}

private struct ArgumentCost {
    static let least = 24
    static let longest = 1024
    static let lambda = 32
    static let library = 64

    var parts = 0
    var steps = 0
    var callsFunction = false
}

extension Codegen {
    mutating func bindArguments(_ calling: [Int], of component: ComponentAST, module: Int, in inner: Scope, hasModifiers: Bool) throws -> [Prop] {
        inner.passesCalls = !calling.isEmpty
        guard !calling.isEmpty, bindsArguments, unrolling == 0, !in3D else { return [] }
        let reads = componentReads(component, module: module).parameters
        var props: [Prop] = []
        for index in calling where index < reads.count {
            let name = component.params[index].0, read = reads[index]
            guard read.count > 1, read.certainty == .always || read.certainty == .unlessOverridden && !hasModifiers,
                  let (argument, origin) = inner.params[name], inner.localCount < Self.maxLocals, props.count < 64 else { continue }
            var cost = ArgumentCost()
            guard measure(argument, origin, &cost), cost.callsFunction, cost.steps * (read.count - 1) >= ArgumentCost.least, !isLiteral(argument, origin) else { continue }
            let value = try propValue(argument, origin)
            if case .constant = value { continue }
            props.append(Prop(.items, value))
            inner.boundArguments[name] = inner.localCount
            inner.localCount += 1
        }
        hasBoundArguments = hasBoundArguments || !props.isEmpty
        inner.passesCalls = props.count < calling.count
        return props
    }

    func reachesCall(_ argument: ExprAST, _ scope: Scope) -> Bool {
        switch argument {
        case .literal, .enumCase, .binding: return false
        case let .field(base, _, _): return reachesCall(base, scope)
        case let .ident(name, _):
            guard scope.passesCalls, boundArgument(name, in: scope) == nil, let (argument, origin) = scope.lookupParam(name) else { return false }
            return reachesCall(argument, origin)
        default: return containsCall(argument)
        }
    }

    func boundArgument(_ name: String, in scope: Scope) -> Int32? {
        guard readsBoundArguments, hasBoundArguments, case let .parameter(_, _, owner)? = scope.lookupReference(name) else { return nil }
        return owner.boundArguments[name]
    }

    private func containsCall(_ e: ExprAST) -> Bool {
        work.add(1)
        switch e {
        case .call: return true
        case .literal, .enumCase, .ident, .binding, .lambda, .awaitCall: return false
        case let .list(items), let .interpolation(items): return items.contains(where: containsCall)
        case let .record(fields): return fields.contains { containsCall($0.1) }
        case let .unary(_, x), let .field(x, _, _): return containsCall(x)
        case let .binary(_, a, b), let .index(a, b): return containsCall(a) || containsCall(b)
        case let .ternary(c, a, b): return containsCall(c) || containsCall(a) || containsCall(b)
        }
    }

    private func isLiteral(_ e: ExprAST, _ scope: Scope) -> Bool {
        switch resolved(e, scope, members: true).0 {
        case .literal, .enumCase, .binding, .list, .record, .lambda: return true
        default: return false
        }
    }

    private mutating func measure(_ e: ExprAST, _ scope: Scope, _ cost: inout ArgumentCost) -> Bool {
        work.add(1)
        cost.parts += 1
        cost.steps += 1
        guard cost.parts <= ArgumentCost.longest else { return false }
        switch e {
        case .literal, .enumCase: return true
        case .binding, .awaitCall: return false
        case let .ident(name, _):
            if boundArgument(name, in: scope) != nil { return true }
            guard let (argument, origin) = scope.lookupParam(name) else { return true }
            return measure(argument, origin, &cost)
        case let .list(items), let .interpolation(items):
            for item in items { guard measure(item, scope, &cost) else { return false } }
            return true
        case let .record(fields):
            for field in fields { guard measure(field.1, scope, &cost) else { return false } }
            return true
        case let .unary(_, x), let .field(x, _, _): return measure(x, scope, &cost)
        case let .binary(_, a, b), let .index(a, b): return measure(a, scope, &cost) && measure(b, scope, &cost)
        case let .ternary(c, a, b): return measure(c, scope, &cost) && measure(a, scope, &cost) && measure(b, scope, &cost)
        case let .lambda(parameters, body, _):
            cost.steps += ArgumentCost.lambda
            let inner = Scope(parent: scope)
            for parameter in parameters { inner.bindLocal(parameter) }
            return measure(body, inner, &cost)
        case let .call(name, args, _):
            guard Self.closure(named: name, in: scope) == nil else { return false }
            let symbol = modules?.symbol(name, module: scope.module) ?? name
            if let function = userFunctions[symbol] {
                guard file.functionTypes[symbol]?.isHigherOrder != true, let steps = functionWork(function.index) else { return false }
                cost.steps += steps
                cost.callsFunction = true
            } else if name.utf8.contains(UInt8(ascii: ".")) {
                guard LoomStandardLibrary.repeatableQueries.contains(name) else { return false }
                cost.steps += ArgumentCost.library
            } else if EachOp.named(name) == nil || !args.contains(where: \.containsLambda) {
                guard name == "cubicBezier" || Builtin.named(name)?.isRepeatable == true else { return false }
            }
            for argument in args { guard measure(argument, scope, &cost) else { return false } }
            return true
        }
    }

    private mutating func functionWork(_ function: Int32) -> Int? {
        if let known = functionSteps[function] { return known }
        var visited: Set<Int32> = [function]
        var pending = [function]
        var steps = 0
        while let current = pending.popLast() {
            work.add(exprs[Int(current)].code.count)
            for instruction in exprs[Int(current)].code {
                steps += 1
                let callee: Int32
                switch instruction {
                case let .host(index, _):
                    guard LoomStandardLibrary.repeatableQueries.contains(functions[Int(index)]) else {
                        functionSteps[function] = .some(nil)
                        return nil
                    }
                    steps += ArgumentCost.library
                    continue
                case let .call(fn, _) where !fn.isRepeatable:
                    functionSteps[function] = .some(nil)
                    return nil
                case let .apply(body, _):
                    if body == function { steps += ArgumentCost.lambda }
                    callee = body
                case let .each(_, body, _):
                    steps += ArgumentCost.lambda
                    callee = body
                default: continue
                }
                if visited.insert(callee).inserted { pending.append(callee) }
            }
        }
        functionSteps[function] = steps
        return steps
    }
}

extension Codegen {
    private mutating func componentReads(_ component: ComponentAST, module: Int) -> ComponentReads {
        let place = SourcePlace(module: module, offset: component.loc.offset)
        if let known = readsOfComponents[place] { return known }
        readsOfComponents[place] = ComponentReads()
        guard nestedReads < 32, !work.isSpent else { return ComponentReads() }
        nestedReads += 1
        defer { nestedReads -= 1 }
        work.add(component.params.count)
        var reads = ComponentReads()
        reads.parameters = Array(repeating: ArgumentReads(), count: component.params.count)
        noteReads(component.body, component.params.map { $0.0 }, .always, isRoot: true, module: module, &reads)
        readsOfComponents[place] = reads
        return reads
    }

    private mutating func noteReads(_ views: [ViewAST], _ names: [String?], _ certainty: ArgumentReads.Certainty, isRoot: Bool, module: Int, _ reads: inout ComponentReads) {
        work.add(views.count)
        var names = names
        let isRoot = isRoot && views.reduce(0) { if case .local = $1 { $0 } else { $0 + 1 } } == 1
        for (index, view) in views.enumerated() {
            guard case let .local(name, value, _, _) = view else {
                noteReads(view, names, certainty, isRoot: isRoot, module: module, &reads)
                continue
            }
            noteReads(value, names, index + 1 < views.count ? certainty : .never, module: module, &reads)
            hide([name], in: &names)
        }
    }

    private mutating func noteReads(_ view: ViewAST, _ names: [String?], _ certainty: ArgumentReads.Certainty, isRoot: Bool, module: Int, _ reads: inout ComponentReads) {
        switch view {
        case .local: break
        case .content: reads.noteSlot("content", certainty)
        case let .slot(name, _, fallback, _):
            reads.noteSlot(name, certainty)
            if let fallback { noteReads(fallback, names, .never, isRoot: false, module: module, &reads) }
        case let .conditional(condition, then, otherwise):
            noteReads(condition, names, certainty, module: module, &reads)
            noteReads(then, names, .never, isRoot: false, module: module, &reads)
            if let otherwise { noteReads(otherwise, names, .never, isRoot: false, module: module, &reads) }
        case let .forEach(item, index, items, key, body, _, _):
            noteReads(items, names, certainty, module: module, &reads)
            let inner = self.names(names, hiding: [item, index ?? item])
            if let key { noteReads(key, inner, .never, module: module, &reads) }
            noteReads(body, inner, .never, isRoot: false, module: module, &reads)
        case let .inlineFor(item, index, _, body, _):
            noteReads(body, self.names(names, hiding: [item, index ?? item]), .never, isRoot: false, module: module, &reads)
        case let .call(name, args, children, _, modifiers, _):
            let own = isRoot ? min(certainty, .unlessOverridden) : certainty
            work.add(modifiers.count + args.count)
            var later = Set<String>()
            for modifier in modifiers.reversed() {
                let isReplaced = !later.insert(modifier.name).inserted
                for argument in modifier.args {
                    if case let .expr(value) = argument.value { noteReads(value, names, isReplaced ? .never : own, module: module, &reads) }
                }
                if let views = modifier.views { noteReads(views, names, certainty, isRoot: false, module: module, &reads) }
            }
            let linked = modules?.symbol(name, module: module) ?? name
            let fromPrelude = module != 0 && file.components[linked] == nil
            if let component = fromPrelude ? modules?.prelude[name] : file.components[linked] {
                let nested = componentReads(component, module: modules?.origins[linked] ?? 0)
                noteArguments(args, of: component, nested, names, certainty, isRoot: isRoot, hasModifiers: !modifiers.isEmpty, module: module, &reads)
                noteSlots(children ?? [], nested, names, certainty, module: module, &reads)
                return
            }
            for argument in args {
                if case let .expr(value) = argument.value { noteReads(value, names, own, module: module, &reads) }
            }
            if let children { noteReads(children, names, name == "Scene3D" ? .never : certainty, isRoot: false, module: module, &reads) }
        }
    }

    private mutating func noteArguments(_ args: [Arg], of component: ComponentAST, _ nested: ComponentReads, _ names: [String?], _ certainty: ArgumentReads.Certainty, isRoot: Bool, hasModifiers: Bool, module: Int, _ reads: inout ComponentReads) {
        let labels = args.compactMap(\.label)
        work.add(component.params.count + args.count * labels.count)
        var next = 0
        for argument in args {
            var position = next
            if let label = argument.label {
                position = component.params.firstIndex { $0.0 == label } ?? component.params.count
            } else {
                while position < component.params.count, labels.contains(component.params[position].0) { position += 1 }
                next = position + 1
            }
            guard case let .expr(value) = argument.value, position < nested.parameters.count else { continue }
            let read = nested.parameters[position]
            var own = read.certainty
            if own == .unlessOverridden { own = hasModifiers ? .never : isRoot ? .unlessOverridden : .always }
            switch value {
            case .list, .record: own = .never
            default: break
            }
            noteReads(value, names, min(certainty, own), count: containsCall(value) && own == .always ? 1 : read.count, module: module, &reads)
        }
    }

    private func names(_ names: [String?], hiding hidden: [String]) -> [String?] {
        work.add(names.count)
        var names = names
        hide(hidden, in: &names)
        return names
    }

    private func hide(_ hidden: [String], in names: inout [String?]) {
        work.add(names.count * hidden.count)
        for name in hidden {
            if let index = names.firstIndex(of: name) { names[index] = nil }
        }
    }

    private mutating func noteSlots(_ children: [ViewAST], _ nested: ComponentReads, _ names: [String?], _ certainty: ArgumentReads.Certainty, module: Int, _ reads: inout ComponentReads) {
        var content: [ViewAST] = []
        for child in children {
            guard case let .slot(name, parameters, body?, _) = child else {
                content.append(child)
                continue
            }
            guard let shown = nested.slots[name] else { continue }
            let hidden = parameters.compactMap { parameter -> String? in
                if case let .ident(name, _) = parameter { name } else { nil }
            }
            noteReads(body, self.names(names, hiding: hidden), min(certainty, shown), isRoot: false, module: module, &reads)
        }
        if let shown = nested.slots["content"] { noteReads(content, names, min(certainty, shown), isRoot: false, module: module, &reads) }
    }

    private func noteReads(_ e: ExprAST, _ names: [String?], _ certainty: ArgumentReads.Certainty, count: Int = 1, module: Int, _ reads: inout ComponentReads) {
        work.add(1)
        func note(_ e: ExprAST, _ certainty: ArgumentReads.Certainty) {
            noteReads(e, names, certainty, count: count, module: module, &reads)
        }
        switch e {
        case .literal, .enumCase, .binding, .awaitCall: break
        case let .ident(name, _):
            work.add(names.count)
            if let index = names.firstIndex(of: name) { reads.parameters[index].add(certainty, count) }
        case let .list(items), let .interpolation(items):
            for item in items { note(item, certainty) }
        case let .record(fields):
            for field in fields { note(field.1, certainty) }
        case let .unary(_, x): note(x, certainty)
        case let .field(base, _, _):
            if case .ident = base { note(base, certainty) } else { note(base, .never) }
        case let .index(base, index):
            if case .ident = base { note(base, certainty) } else { note(base, .never) }
            note(index, certainty)
        case let .binary(op, a, b):
            note(a, certainty)
            note(b, op.shortCircuits ? .never : certainty)
        case let .ternary(condition, a, b):
            note(condition, certainty)
            note(a, .never)
            note(b, .never)
        case let .lambda(parameters, body, _):
            noteReads(body, self.names(names, hiding: parameters), .never, count: count, module: module, &reads)
        case let .call(name, args, _):
            let symbol = modules?.symbol(name, module: module) ?? name
            let isInlined = inlineBodies[symbol] != nil || file.functionTypes[symbol]?.isHigherOrder == true || names.contains(name)
            work.add(names.count)
            for argument in args { note(argument, isInlined ? .never : certainty) }
        }
    }
}
