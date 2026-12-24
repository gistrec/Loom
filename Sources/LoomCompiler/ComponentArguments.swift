import LoomCore

struct ArgumentReads {
    var isSure = false
    var count = 0
}

struct ArgumentCost {
    static let least = 64
    static let longest = 1024
    static let repeated = 64
    static let library = 64

    var parts = 0
    var steps = 0
    var callsFunction = false
    var isRepeatable = true
}

extension Codegen {
    mutating func viewsSharingArguments(_ component: ComponentAST, _ scope: Scope) throws -> [Int32] {
        let locals = scope.localCount
        let bound = try bindArguments(of: component, in: scope)
        let out = try views(component.body, scope)
        guard !bound.isEmpty, !out.isEmpty else { return out }
        return [add(Node(kind: .bind, props: bound, children: out, locals: UInt8(clamping: locals)))]
    }

    private mutating func bindArguments(of component: ComponentAST, in scope: Scope) throws -> [Prop] {
        guard !scope.argumentCosts.isEmpty, bindsArguments, !in3D,
              scope.argumentCosts.values.contains(where: { $0.isRepeatable && $0.callsFunction }) else { return [] }
        let reads = componentReads(component, module: scope.module)
        var props: [Prop] = []
        for (index, (name, _)) in component.params.enumerated() where index < reads.count {
            guard reads[index].isSure, let cost = scope.argumentCosts[name], cost.isRepeatable, cost.callsFunction,
                  cost.steps * (reads[index].count - 1) >= ArgumentCost.least, scope.localCount < Self.maxLocals, props.count < 64,
                  let (argument, origin) = scope.params[name], !isLiteral(argument, origin) else { continue }
            let value = try propValue(argument, origin)
            if case .constant = value { continue }
            props.append(Prop(.items, value))
            scope.boundArguments[name] = scope.localCount
            scope.valueNumbers[name] = nil
            scope.argumentCosts[name] = nil
            scope.localCount += 1
        }
        hasBoundArguments = hasBoundArguments || !props.isEmpty
        scope.hasArgumentCosts = !scope.argumentCosts.isEmpty
        return props
    }

    mutating func noteCost(of argument: ExprAST, _ origin: Scope, as name: String, in scope: Scope) {
        switch argument {
        case .literal, .enumCase, .binding: return
        case .ident where !origin.hasArgumentCosts: return
        default: guard origin.hasArgumentCosts || containsCall(argument) else { return }
        }
        var cost = ArgumentCost()
        cost.isRepeatable = measure(argument, origin, &cost)
        guard cost.callsFunction || !cost.isRepeatable else { return }
        scope.argumentCosts[name] = cost
        scope.hasArgumentCosts = true
    }

    func boundArgument(_ name: String, in scope: Scope) -> Int32? {
        guard readsBoundArguments, hasBoundArguments, case let .parameter(_, _, owner)? = scope.lookupReference(name) else { return nil }
        return owner.boundArguments[name]
    }

    private func containsCall(_ e: ExprAST) -> Bool {
        work.add(1)
        switch e {
        case .call, .lambda, .awaitCall: return true
        case .literal, .enumCase, .ident, .binding: return false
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
            guard scope.hasArgumentCosts, case let .parameter(_, _, owner)? = scope.lookupReference(name), let known = owner.argumentCosts[name] else { return true }
            cost.steps += known.steps
            cost.callsFunction = cost.callsFunction || known.callsFunction
            return known.isRepeatable
        case let .list(items), let .interpolation(items):
            for item in items { guard measure(item, scope, &cost) else { return false } }
            return true
        case let .record(fields):
            for field in fields { guard measure(field.1, scope, &cost) else { return false } }
            return true
        case let .field(base, _, _):
            if scope.hasArgumentCosts {
                let (value, origin) = resolved(e, scope, members: true)
                if case .field = value {} else { return measure(value, origin, &cost) }
            }
            return measure(base, scope, &cost)
        case let .unary(_, x): return measure(x, scope, &cost)
        case let .binary(_, a, b), let .index(a, b): return measure(a, scope, &cost) && measure(b, scope, &cost)
        case let .ternary(c, a, b): return measure(c, scope, &cost) && measure(a, scope, &cost) && measure(b, scope, &cost)
        case let .lambda(parameters, body, _):
            cost.steps += ArgumentCost.repeated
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
                    if body == function { steps += ArgumentCost.repeated }
                    callee = body
                case let .each(_, body, _):
                    steps += ArgumentCost.repeated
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
    private mutating func componentReads(_ component: ComponentAST, module: Int) -> [ArgumentReads] {
        let place = SourcePlace(module: module, offset: component.loc.offset)
        if let known = readsOfComponents[place] { return known }
        readsOfComponents[place] = []
        guard nestedReads < 32, !work.isSpent else { return [] }
        nestedReads += 1
        defer { nestedReads -= 1 }
        work.add(component.params.count)
        var reads = Array(repeating: ArgumentReads(), count: component.params.count)
        noteReads(component.body, component.params.map { $0.0 }, isSure: true, module: module, &reads)
        readsOfComponents[place] = reads
        return reads
    }

    private mutating func noteReads(_ views: [ViewAST], _ names: [String?], isSure: Bool, module: Int, _ reads: inout [ArgumentReads]) {
        work.add(views.count + names.count)
        var names = names
        for (index, view) in views.enumerated() {
            switch view {
            case let .local(name, value, _, _):
                noteReads(value, names, isSure: isSure && index + 1 < views.count, module: module, &reads)
                hide([name], in: &names)
            case .content: break
            case let .slot(_, _, body, _): noteReads(body ?? [], names, isSure: false, module: module, &reads)
            case let .conditional(condition, then, otherwise):
                noteReads(condition, names, isSure: isSure, module: module, &reads)
                noteReads(then, names, isSure: false, module: module, &reads)
                noteReads(otherwise ?? [], names, isSure: false, module: module, &reads)
            case let .forEach(item, index, items, _, body, _, _):
                noteReads(items, names, isSure: isSure, module: module, &reads)
                var inner = names
                hide([item, index ?? item], in: &inner)
                noteReads(body, inner, isSure: false, module: module, &reads)
            case let .inlineFor(item, index, _, body, _):
                var inner = names
                hide([item, index ?? item], in: &inner)
                noteReads(body, inner, isSure: false, module: module, &reads)
            case let .call(name, args, children, _, modifiers, _):
                for modifier in modifiers {
                    noteReads(modifier.args, names, isSure: false, module: module, &reads)
                    noteReads(modifier.views ?? [], names, isSure: false, module: module, &reads)
                }
                let linked = modules?.symbol(name, module: module) ?? name
                let fromPrelude = module != 0 && file.components[linked] == nil
                let component = fromPrelude ? modules?.prelude[name] : file.components[linked]
                if let component {
                    let nested = componentReads(component, module: modules?.origins[linked] ?? 0)
                    noteArguments(args, of: component, nested, names, isSure: isSure, module: module, &reads)
                } else {
                    noteReads(args, names, isSure: isSure, module: module, &reads)
                }
                noteReads(children ?? [], names, isSure: isSure && component == nil && name != "Scene3D", module: module, &reads)
            }
        }
    }

    private func noteReads(_ args: [Arg], _ names: [String?], isSure: Bool, module: Int, _ reads: inout [ArgumentReads]) {
        for argument in args {
            if case let .expr(value) = argument.value { noteReads(value, names, isSure: isSure, module: module, &reads) }
        }
    }

    private func noteArguments(_ args: [Arg], of component: ComponentAST, _ nested: [ArgumentReads], _ names: [String?], isSure: Bool, module: Int, _ reads: inout [ArgumentReads]) {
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
            guard case let .expr(value) = argument.value, position < nested.count, nested[position].count > 0 else { continue }
            noteReads(value, names, isSure: isSure && nested[position].isSure, count: nested[position].count, module: module, &reads)
        }
    }

    private func hide(_ hidden: [String], in names: inout [String?]) {
        work.add(names.count * hidden.count)
        for name in hidden {
            if let index = names.firstIndex(of: name) { names[index] = nil }
        }
    }

    private func noteReads(_ e: ExprAST, _ names: [String?], isSure: Bool, count: Int = 1, module: Int, _ reads: inout [ArgumentReads]) {
        work.add(1)
        func note(_ e: ExprAST, isSure: Bool) {
            noteReads(e, names, isSure: isSure, count: count, module: module, &reads)
        }
        switch e {
        case .literal, .enumCase, .binding, .awaitCall: break
        case let .ident(name, _):
            work.add(names.count)
            guard let index = names.firstIndex(of: name) else { return }
            reads[index].isSure = reads[index].isSure || isSure
            reads[index].count = min(64, reads[index].count + count)
        case let .list(items), let .interpolation(items):
            for item in items { note(item, isSure: isSure) }
        case let .record(fields):
            for field in fields { note(field.1, isSure: false) }
        case let .unary(_, x): note(x, isSure: isSure)
        case let .field(base, _, _): note(base, isSure: isSure && Self.isPath(base))
        case let .index(base, index):
            note(base, isSure: isSure && Self.isPath(base))
            note(index, isSure: isSure)
        case let .binary(op, a, b):
            note(a, isSure: isSure)
            note(b, isSure: isSure && !op.shortCircuits)
        case let .ternary(condition, a, b):
            note(condition, isSure: isSure)
            note(a, isSure: false)
            note(b, isSure: false)
        case let .lambda(parameters, body, _):
            var inner = names
            hide(parameters, in: &inner)
            noteReads(body, inner, isSure: false, count: count, module: module, &reads)
        case let .call(name, args, _):
            let symbol = modules?.symbol(name, module: module) ?? name
            let isInlined = inlineBodies[symbol] != nil || file.functionTypes[symbol]?.isHigherOrder == true || names.contains(name)
            work.add(names.count)
            for argument in args { note(argument, isSure: isSure && !isInlined) }
        }
    }

    private static func isPath(_ e: ExprAST) -> Bool {
        switch e {
        case .ident: return true
        case let .field(base, _, _): return isPath(base)
        default: return false
        }
    }
}
