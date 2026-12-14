import MotiveEngine

/// A stable identifier for one occurrence in a Sim's memory history.
///
/// Identifiers are unique within one Sim's history. The same identifier may
/// appear in another Sim's history when both remember the same event.
public struct MemoryID: StringIdentifier {
    /// The game-defined identifier.
    public let rawValue: String

    /// Creates an identifier from a nonempty string.
    public init?(_ rawValue: String) {
        guard !rawValue.isEmpty else { return nil }
        self.rawValue = rawValue
    }
}

/// A notable, game-reported fact in a Sim's memory history.
///
/// The game interprets `eventID` for display. Related identifiers let it
/// describe the other Sims or items involved without storing presentation
/// text in SWAF.
public struct SWAFMemory: Equatable, Sendable {
    /// The unique occurrence within the owning Sim's memory history.
    public let id: MemoryID

    /// The game-defined kind of event this memory records.
    public let eventID: GameEventID

    /// Other Sims involved in the event, in game-supplied order.
    public let relatedSimIDs: [SimID]

    /// Items involved in the event, in game-supplied order.
    public let relatedItemIDs: [ItemInstanceID]

    /// Creates a memory record.
    public init(
        id: MemoryID,
        eventID: GameEventID,
        relatedSimIDs: [SimID] = [],
        relatedItemIDs: [ItemInstanceID] = []
    ) {
        self.id = id
        self.eventID = eventID
        self.relatedSimIDs = relatedSimIDs
        self.relatedItemIDs = relatedItemIDs
    }
}

/// An invalid memory operation or restored memory history.
public enum SWAFMemoryError: Error, Equatable, Sendable {
    /// An occurrence identifier already appears in this Sim's history.
    case duplicateID(MemoryID)
}
