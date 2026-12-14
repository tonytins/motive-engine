import MotiveEngine

/// A stable identifier for one lifetime want.
public struct LifetimeWantID: StringIdentifier {
    /// The content-defined identifier.
    public let rawValue: String

    /// Creates an identifier from a nonempty string.
    public init?(_ rawValue: String) {
        guard !rawValue.isEmpty else { return nil }
        self.rawValue = rawValue
    }
}

/// Reusable content for one lifetime want.
public struct LifetimeWantDefinition: Equatable, Sendable {
    /// The stable identifier.
    public let id: LifetimeWantID

    /// The player-facing description.
    public let name: String

    /// The memory event counted toward this goal.
    public let eventID: GameEventID

    /// The number of matching memories needed to complete the goal.
    public let requiredMemoryCount: Int

    /// Tags used to recommend this goal, never to restrict selection.
    public let recommendationTags: Set<SWAFTag>

    /// Creates validated lifetime-want content.
    ///
    /// - Parameters:
    ///   - id: The stable content identifier.
    ///   - name: The player-facing description.
    ///   - eventID: The game event recorded in matching memories.
    ///   - requiredMemoryCount: How many matching memories complete the goal.
    ///   - recommendationTags: Tags that may recommend this goal.
    /// - Throws: ``LifetimeWantDefinitionError`` for an empty name or a
    ///   required memory count that is not positive.
    public init(
        id: LifetimeWantID,
        name: String,
        eventID: GameEventID,
        requiredMemoryCount: Int = 1,
        recommendationTags: Set<SWAFTag> = []
    ) throws {
        guard !name.isEmpty else {
            throw LifetimeWantDefinitionError.emptyName(id)
        }
        guard requiredMemoryCount > 0 else {
            throw LifetimeWantDefinitionError.invalidRequiredMemoryCount(id)
        }
        self.id = id
        self.name = name
        self.eventID = eventID
        self.requiredMemoryCount = requiredMemoryCount
        self.recommendationTags = recommendationTags
    }
}

/// Invalid lifetime-want content.
public enum LifetimeWantDefinitionError: Error, Equatable, Sendable {
    /// The player-facing name is empty.
    case emptyName(LifetimeWantID)

    /// The required memory count is not positive.
    case invalidRequiredMemoryCount(LifetimeWantID)
}

/// An invalid collection of lifetime-want definitions.
public enum LifetimeWantCatalogError: Error, Equatable, Sendable {
    /// Two definitions use the same identifier.
    case duplicateID(LifetimeWantID)
}

/// One Sim's selected lifetime want and optional target.
public struct LifetimeWantState: Equatable, Sendable {
    /// The selected definition.
    public let definitionID: LifetimeWantID

    /// The Sim or item that matching memories must list as related, if any.
    public let target: WantFearTarget?

    /// Creates a lifetime-want selection.
    public init(definitionID: LifetimeWantID, target: WantFearTarget? = nil) {
        self.definitionID = definitionID
        self.target = target
    }
}

/// Progress derived from one Sim's memory history.
public struct LifetimeWantProgress: Equatable, Sendable {
    /// The selected definition.
    public let definitionID: LifetimeWantID

    /// The number of memories matching the goal.
    public let matchingMemoryCount: Int

    /// The number of matching memories required for completion.
    public let requiredMemoryCount: Int

    /// Whether enough matching memories have been recorded.
    public var isComplete: Bool {
        matchingMemoryCount >= requiredMemoryCount
    }
}

/// A fact reported by the lifetime-want system.
public enum LifetimeWantEvent: Equatable, Sendable {
    /// The selected lifetime want became complete.
    case completed(simID: SimID, lifetimeWantID: LifetimeWantID)
}

/// The state and ordered events produced by one lifetime-want operation.
public struct LifetimeWantUpdate: Equatable, Sendable {
    /// The resulting per-Sim SWAF state.
    public let state: AspirationState

    /// Facts produced by the operation, in order.
    public let events: [LifetimeWantEvent]

    init(state: AspirationState, events: [LifetimeWantEvent] = []) {
        self.state = state
        self.events = events
    }
}

/// An invalid lifetime-want operation or restored selection.
public enum LifetimeWantError: Error, Equatable, Sendable {
    /// The selected definition is missing from the catalog.
    case missingDefinition(LifetimeWantID)
}

extension LifetimeWantDefinition {
    static func decode(from element: SWAFXMLElement) throws -> LifetimeWantDefinition {
        try element.validate(
            attributes: ["id", "name", "event", "required-memories"],
            children: ["recommendation-tags"]
        )

        let rawID = try element.requiredAttribute("id")
        guard let id = LifetimeWantID(rawID) else {
            throw SWAFXMLError.invalidValue(rawID, element: element.name, attribute: "id")
        }
        let rawEventID = try element.requiredAttribute("event")
        guard let eventID = GameEventID(rawEventID) else {
            throw SWAFXMLError.invalidValue(rawEventID, element: element.name, attribute: "event")
        }
        let name = try element.requiredAttribute("name")
        let rawCount = try element.requiredAttribute("required-memories")
        guard let requiredMemoryCount = Int(rawCount) else {
            throw SWAFXMLError.invalidValue(rawCount, element: element.name, attribute: "required-memories")
        }

        let recommendationTags: Set<SWAFTag>
        if let tags = try element.optionalChild("recommendation-tags") {
            try tags.validate(attributes: [], children: ["tag"])
            recommendationTags = try Set(tags.childElements(named: "tag").map { tagElement in
                try tagElement.validate(attributes: ["value"], children: [])
                let rawValue = try tagElement.requiredAttribute("value")
                guard let tag = SWAFTag(rawValue) else {
                    throw SWAFXMLError.invalidValue(rawValue, element: tagElement.name, attribute: "value")
                }
                return tag
            })
        } else {
            recommendationTags = []
        }

        return try LifetimeWantDefinition(
            id: id,
            name: name,
            eventID: eventID,
            requiredMemoryCount: requiredMemoryCount,
            recommendationTags: recommendationTags
        )
    }
}
