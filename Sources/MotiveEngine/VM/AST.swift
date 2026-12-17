/// A three-valued truth value used by comparisons and logical expressions.
public enum Trilean: Sendable, Equatable {
    /// The Robusta literal `True`.
    case trueValue

    /// The Robusta literal `False`.
    case falseValue

    /// The Robusta literal `Unknown`, also the result of comparing with `None`.
    case unknown

    /// Whether the value is true. `unknown` counts as false.
    public var booleanValue: Bool {
        self == .trueValue
    }

    /// The logical negation. The negation of `unknown` is `unknown`.
    public func negated() -> Trilean {
        switch self {
        case .trueValue: .falseValue
        case .falseValue: .trueValue
        case .unknown: .unknown
        }
    }

    /// Three-valued AND: false if either is false, otherwise unknown if either is unknown.
    public func conjunction(with other: Trilean) -> Trilean {
        if self == .falseValue || other == .falseValue { return .falseValue }
        if self == .unknown || other == .unknown { return .unknown }
        return .trueValue
    }

    /// Three-valued OR: true if either is true, otherwise unknown if either is unknown.
    public func disjunction(with other: Trilean) -> Trilean {
        if self == .trueValue || other == .trueValue { return .trueValue }
        if self == .unknown || other == .unknown { return .unknown }
        return .falseValue
    }
}

/// An expression in the Robusta abstract syntax tree.
public indirect enum Expression: Sendable, Equatable {
    /// A number literal.
    case number(Double)

    /// A `true` or `false` literal.
    case boolean(Bool)

    /// A `True`, `False`, or `Unknown` literal.
    case trilean(Trilean)

    /// A string literal.
    case string(String)

    /// The empty value, `None`.
    case none

    /// A reference to a name.
    case variable(String)

    /// A dotted name, such as `sim.hunger`.
    case member(Expression, String)

    /// A function call and its arguments.
    case call(Expression, [Expression])

    /// An operator applied to one operand.
    case unary(UnaryOperator, Expression)

    /// An operator applied to a left and a right operand.
    case binary(Expression, BinaryOperator, Expression)
}

/// A unary operator supported by Robusta expressions.
public enum UnaryOperator: Sendable, Equatable {
    /// Logical negation, written `!`.
    case not

    /// Numeric negation, written `-`.
    case negate
}

/// A binary operator supported by Robusta expressions.
public enum BinaryOperator: String, Sendable, Equatable, CaseIterable {
    /// Adds numbers or joins strings, written `+`.
    case add

    /// Subtracts numbers, written `-`.
    case subtract

    /// Multiplies numbers, written `*`.
    case multiply

    /// Divides numbers, written `/`.
    case divide

    /// Tests for equality, written `==`.
    case equal

    /// Tests for inequality, written `!=`.
    case notEqual

    /// Compares numbers, written `<`.
    case lessThan

    /// Compares numbers, written `<=`.
    case lessThanOrEqual

    /// Compares numbers, written `>`.
    case greaterThan

    /// Compares numbers, written `>=`.
    case greaterThanOrEqual

    /// Logical AND, written `&&`.
    case and

    /// Logical OR, written `||`.
    case or

    // Short spellings kept for source compatibility with earlier clients.

    /// The spelling formerly used for ``subtract``.
    public static var sub: Self { .subtract }
    /// The spelling formerly used for ``multiply``.
    public static var mul: Self { .multiply }
    /// The spelling formerly used for ``divide``.
    public static var div: Self { .divide }
    /// The spelling formerly used for ``equal``.
    public static var eq: Self { .equal }
    /// The spelling formerly used for ``notEqual``.
    public static var neq: Self { .notEqual }
    /// The spelling formerly used for ``lessThan``.
    public static var lt: Self { .lessThan }
    /// The spelling formerly used for ``lessThanOrEqual``.
    public static var lte: Self { .lessThanOrEqual }
    /// The spelling formerly used for ``greaterThan``.
    public static var gt: Self { .greaterThan }
    /// The spelling formerly used for ``greaterThanOrEqual``.
    public static var gte: Self { .greaterThanOrEqual }
}

/// A pattern that can be matched against a Robusta value.
public enum MatchPattern: Sendable, Equatable {
    /// Matches a Bool literal.
    case boolean(Bool)

    /// Matches a Trilean literal.
    case trilean(Trilean)

    /// Matches a number literal.
    case number(Double)

    /// Matches a string literal.
    case string(String)

    /// Matches `None`.
    case none

    /// Matches anything, written `_`.
    case wildcard
}

/// A top-level declaration or executable statement in a Robusta program.
public indirect enum Statement: Sendable, Equatable {
    /// Declares a `val` or `mut val` binding.
    case value(name: String, isMutable: Bool, expression: Expression)

    /// Assigns to an existing `mut val` binding.
    case assign(name: String, expression: Expression)

    /// Evaluates an expression and ignores its value.
    case expression(Expression)

    /// Writes a value as one line of output.
    case print(Expression)

    /// Declares a function.
    case function(name: String, parameters: [String], body: [Statement])

    /// Declares a `mod`, a namespace of functions.
    case module(name: String, body: [Statement])

    /// Declares a state of the program's state machine.
    case state(name: String, body: [Statement])

    /// Moves the program to another state.
    case transition(to: String)

    /// Runs one of two blocks, depending on a condition.
    case conditional(condition: Expression, then: [Statement], otherwise: [Statement])

    /// Repeats a block while a condition is true.
    case loop(condition: Expression, body: [Statement])

    /// Runs the first case whose pattern matches a value.
    case match(expression: Expression, cases: [(MatchPattern, [Statement])])

    /// Runs a `try` block, and its `catch` block if the first fails.
    case attempt(body: [Statement], errorName: String, handler: [Statement])

    /// Raises an error with a value.
    case throwValue(Expression)

    /// Returns from a function, with or without a value.
    case returnValue(Expression?)

    /// Returns whether two statements contain equivalent data.
    public static func == (lhs: Statement, rhs: Statement) -> Bool {
        switch (lhs, rhs) {
        case let (.value(ln, lm, le), .value(rn, rm, re)):
            ln == rn && lm == rm && le == re
        case let (.assign(ln, le), .assign(rn, re)):
            ln == rn && le == re
        case let (.expression(left), .expression(right)):
            left == right
        case let (.print(left), .print(right)):
            left == right
        case let (.function(ln, lp, lb), .function(rn, rp, rb)):
            ln == rn && lp == rp && lb == rb
        case let (.module(ln, lb), .module(rn, rb)):
            ln == rn && lb == rb
        case let (.state(ln, lb), .state(rn, rb)):
            ln == rn && lb == rb
        case let (.transition(left), .transition(right)):
            left == right
        case let (.conditional(lc, lt, lo), .conditional(rc, rt, ro)):
            lc == rc && lt == rt && lo == ro
        case let (.loop(lc, lb), .loop(rc, rb)):
            lc == rc && lb == rb
        case let (.match(le, lc), .match(re, rc)):
            le == re && lc.elementsEqual(rc, by: ==)
        case let (.attempt(lb, ln, lh), .attempt(rb, rn, rh)):
            lb == rb && ln == rn && lh == rh
        case let (.throwValue(left), .throwValue(right)):
            left == right
        case let (.returnValue(left), .returnValue(right)):
            left == right
        default:
            false
        }
    }
}
