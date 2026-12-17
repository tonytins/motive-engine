import Foundation

/// A single lexical token, one unit of Robusta source text.
public struct Token: Sendable, Equatable {
    /// What the token is.
    public let kind: TokenKind

    /// The 1-based source line the token came from.
    public let line: Int

    /// Creates a token.
    public init(kind: TokenKind, line: Int) {
        self.kind = kind
        self.line = line
    }
}

/// The kind of value a single token carries.
public enum TokenKind: Sendable, Equatable {
    /// A reserved word.
    case keyword(Keyword)

    /// A name chosen by the script's author.
    case identifier(String)

    /// An integer or decimal literal.
    case numberLiteral(Double)

    /// A quoted string, with its escapes already replaced.
    case stringLiteral(String)

    /// Punctuation or an operator.
    case symbol(Symbol)

    /// The end of the source text.
    case endOfInput
}

/// A reserved word in Robusta's frontend syntax.
///
/// Cases whose Swift name would collide with a Swift keyword carry an
/// explicit raw value instead of a backtick-escaped case name, matching how
/// ``Trilean`` avoided the same collision.
public enum Keyword: String, Sendable, Equatable, CaseIterable {
    /// Starts a module.
    case mod

    /// Starts a state declaration or a state transition.
    case state

    /// Closes a block.
    case end

    /// Starts a function declaration.
    case funcKeyword = "func"

    /// Declares a binding.
    case val

    /// Makes a `val` binding mutable.
    case mut

    /// Starts a conditional block.
    case ifKeyword = "if"

    /// Starts the alternative of a conditional block.
    case elseKeyword = "else"

    /// Starts a match block.
    case match

    /// Starts one case of a match block.
    case caseKeyword = "case"

    /// Starts a block whose errors are caught.
    case tryKeyword = "try"

    /// Names the error message and starts its handler.
    case catchKeyword = "catch"

    /// Raises an error.
    case throwKeyword = "throw"

    /// Starts a loop.
    case whileKeyword = "while"

    /// Writes one line of output.
    case print

    /// Returns from a function.
    case returnKeyword = "return"

    /// The Bool literal `true`.
    case trueKeyword = "true"

    /// The Trilean literal `True`.
    case trueTrileanKeyword = "True"

    /// The Bool literal `false`.
    case falseKeyword = "false"

    /// The Trilean literal `False`.
    case falseTrileanKeyword = "False"

    /// The Trilean literal `Unknown`.
    case unknownKeyword = "Unknown"

    /// The alternative spelling `unknown`.
    case lowercaseUnknownKeyword = "unknown"

    /// The empty value `None`.
    case noneKeyword = "None"
}

/// A punctuation or operator symbol.
public enum Symbol: String, Sendable, Equatable, CaseIterable {
    /// Opens a group, parameter list, or argument list.
    case leftParenthesis = "("

    /// Closes a group, parameter list, or argument list.
    case rightParenthesis = ")"

    /// Separates parameters or arguments.
    case comma = ","

    /// Separates the parts of a dotted name.
    case dot = "."

    /// Adds numbers or joins strings.
    case plus = "+"

    /// Subtracts or negates numbers.
    case minus = "-"

    /// Multiplies numbers.
    case asterisk = "*"

    /// Divides numbers.
    case slash = "/"

    /// Tests for equality.
    case equalEqual = "=="

    /// Tests for inequality.
    case notEqual = "!="

    /// Tests whether the left number is smaller.
    case lessThan = "<"

    /// Tests whether the left number is no larger.
    case lessThanOrEqual = "<="

    /// Tests whether the left number is larger.
    case greaterThan = ">"

    /// Tests whether the left number is no smaller.
    case greaterThanOrEqual = ">="

    /// Logical AND.
    case andAnd = "&&"

    /// Logical OR.
    case orOr = "||"

    /// Logical negation.
    case not = "!"

    /// Gives a binding its value.
    case equal = "="

    /// The catch-all case of a match block.
    case underscore = "_"
}