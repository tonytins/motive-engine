/// One Sim's directed relationship value toward another Sim.
public struct SimRelationship: Equatable, Sendable {
    /// The Sim whose relationship value this is.
    public let fromSimID: SimID

    /// The Sim this relationship refers to.
    public let toSimID: SimID

    /// The relationship value in the range `0...100`.
    public let value: Double

    /// Creates a directed relationship.
    ///
    /// - Throws: ``SimRelationshipError`` when the Sims are the same or the
    ///   value is non-finite or outside `0...100`.
    public init(from fromSimID: SimID, to toSimID: SimID, value: Double) throws {
        guard fromSimID != toSimID else {
            throw SimRelationshipError.sameSim
        }
        guard value.isFinite, (0...100).contains(value) else {
            throw SimRelationshipError.invalidValue
        }
        self.fromSimID = fromSimID
        self.toSimID = toSimID
        self.value = value
    }
}

/// An invalid directed relationship.
public enum SimRelationshipError: Error, Equatable, Sendable {
    /// A Sim cannot have a relationship value toward itself.
    case sameSim

    /// The relationship value is non-finite or outside `0...100`.
    case invalidValue
}

struct SimRelationshipPair: Hashable, Sendable {
    let fromSimID: SimID
    let toSimID: SimID
}
