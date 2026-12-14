import Foundation
import MotiveEngine

/// A game-defined label that shapes which wants and fears a Sim rolls.
///
/// Tags stand in for aspirations, life stages, traits, hobbies, seasons, and
/// recent events, such as `aspiration:romance` or `stage:teen`. The engine
/// only compares tags; their meaning belongs to the game.
public struct SWAFTag: StringIdentifier {
    /// The game-defined label.
    public let rawValue: String

    /// Creates a tag from a nonempty string.
    public init?(_ rawValue: String) {
        guard !rawValue.isEmpty else { return nil }
        self.rawValue = rawValue
    }
}

/// A stable identifier for one want or fear definition.
public struct WantFearID: StringIdentifier {
    /// The content-defined identifier.
    public let rawValue: String

    /// Creates an identifier from a nonempty string.
    public init?(_ rawValue: String) {
        guard !rawValue.isEmpty else { return nil }
        self.rawValue = rawValue
    }
}

/// A stable identifier for an event the game reports, such as a promotion.
public struct GameEventID: StringIdentifier {
    /// The game-defined identifier.
    public let rawValue: String

    /// Creates an identifier from a nonempty string.
    public init?(_ rawValue: String) {
        guard !rawValue.isEmpty else { return nil }
        self.rawValue = rawValue
    }
}

/// Whether an entry is something a Sim wants or something it fears.
public enum WantFearKind: String, Codable, Sendable {
    /// Fulfilling it raises aspiration and earns reward points.
    case want

    /// Realizing it lowers aspiration and costs reward points.
    case fear
}

/// What causes a want to be fulfilled or a fear to be realized.
public enum WantFearTrigger: Equatable, Sendable {
    /// The game reports the named event for the Sim.
    case gameEvent(GameEventID)

    /// The Sim completes an interaction.
    ///
    /// A `nil` identifier matches any value; at least one must be supplied.
    case interactionCompleted(
        itemDefinitionID: ItemDefinitionID?,
        interactionDefinitionID: InteractionDefinitionID?
    )

    /// The Sim's motive is below the level when its wants and fears are checked.
    case motiveBelow(MotiveType, level: Double)
}

/// Reusable content for one want or fear.
public struct WantFearDefinition: Equatable, Sendable {
    /// The stable identifier.
    public let id: WantFearID

    /// Whether this is a want or a fear.
    public let kind: WantFearKind

    /// The player-facing description.
    public let name: String

    /// What fulfills the want or realizes the fear.
    public let trigger: WantFearTrigger

    /// Tags a Sim must have for this entry to be rolled.
    public let requiredTags: Set<SWAFTag>

    /// The roll weight before tag and motive adjustments.
    public let baseWeight: Double

    /// Weight added for each tag the Sim has. Negative values discourage.
    public let tagWeights: [SWAFTag: Double]

    /// Weight added per motive, scaled by that motive's urgency.
    ///
    /// Urgency is `(100 - level) / 100`, as in autonomy scoring, so a tired
    /// Sim is more likely to roll an entry weighted toward energy.
    public let motiveWeights: [MotiveType: Double]

    /// Aspiration gained for a want or lost for a fear, from 0 to 100.
    public let aspirationPoints: Double

    /// Reward points earned for a want or lost for a fear.
    public let rewardPoints: Int

    /// Creates validated want or fear content.
    ///
    /// - Throws: ``WantFearDefinitionError`` for an empty name, an
    ///   interaction trigger without identifiers, a motive level outside
    ///   `0...100`, non-finite or negative base weight, non-finite tag or
    ///   motive weights, or out-of-range points.
    public init(
        id: WantFearID,
        kind: WantFearKind,
        name: String,
        trigger: WantFearTrigger,
        requiredTags: Set<SWAFTag> = [],
        baseWeight: Double = 1,
        tagWeights: [SWAFTag: Double] = [:],
        motiveWeights: [MotiveType: Double] = [:],
        aspirationPoints: Double,
        rewardPoints: Int
    ) throws {
        guard !name.isEmpty else {
            throw WantFearDefinitionError.emptyName(id)
        }
        switch trigger {
        case .gameEvent:
            break
        case let .interactionCompleted(itemDefinitionID, interactionDefinitionID):
            guard itemDefinitionID != nil || interactionDefinitionID != nil else {
                throw WantFearDefinitionError.invalidTrigger(id)
            }
        case let .motiveBelow(_, level):
            guard level.isFinite, (MotiveLevels.minimumValue ... MotiveLevels.maximumValue).contains(level) else {
                throw WantFearDefinitionError.invalidTrigger(id)
            }
        }
        guard baseWeight.isFinite, baseWeight >= 0,
              tagWeights.values.allSatisfy(\.isFinite),
              motiveWeights.values.allSatisfy(\.isFinite)
        else {
            throw WantFearDefinitionError.invalidWeight(id)
        }
        guard aspirationPoints.isFinite,
              (0 ... AspirationState.maximumAspiration).contains(aspirationPoints)
        else {
            throw WantFearDefinitionError.invalidAspirationPoints(id)
        }
        guard rewardPoints >= 0 else {
            throw WantFearDefinitionError.invalidRewardPoints(id)
        }

        self.id = id
        self.kind = kind
        self.name = name
        self.trigger = trigger
        self.requiredTags = requiredTags
        self.baseWeight = baseWeight
        self.tagWeights = tagWeights
        self.motiveWeights = motiveWeights
        self.aspirationPoints = aspirationPoints
        self.rewardPoints = rewardPoints
    }

    /// The roll weight for a Sim, or zero when the entry cannot be rolled.
    ///
    /// The weight is the base weight, plus the weight of each tag the Sim
    /// has, plus each motive weight multiplied by that motive's urgency.
    /// Missing required tags or a total at or below zero yield zero.
    public func rollWeight(tags: Set<SWAFTag>, motives: MotiveLevels) -> Double {
        guard requiredTags.isSubset(of: tags) else {
            return 0
        }
        var weight = baseWeight
        for (tag, tagWeight) in tagWeights where tags.contains(tag) {
            weight += tagWeight
        }
        for (motiveType, motiveWeight) in motiveWeights {
            let urgency = (MotiveLevels.maximumValue - motives.level(for: motiveType))
                / MotiveLevels.maximumValue
            weight += motiveWeight * urgency
        }
        return weight.isFinite && weight > 0 ? weight : 0
    }
}

/// Invalid want or fear content.
public enum WantFearDefinitionError: Error, Equatable, Sendable {
    /// The player-facing name is empty.
    case emptyName(WantFearID)

    /// The trigger cannot match anything or has an invalid motive level.
    case invalidTrigger(WantFearID)

    /// A weight is non-finite, or the base weight is negative.
    case invalidWeight(WantFearID)

    /// Aspiration points are non-finite or outside `0...100`.
    case invalidAspirationPoints(WantFearID)

    /// Reward points are negative.
    case invalidRewardPoints(WantFearID)
}

/// An invalid want and fear catalog.
public enum WantFearCatalogError: Error, Equatable, Sendable {
    /// Two definitions use the same identifier.
    case duplicateID(WantFearID)

    /// An XML motive weight or trigger names an unknown motive.
    case unknownMotive(String)
}

/// Reusable want, fear, and lifetime-want definitions indexed by stable ID.
public struct WantFearCatalog: Sendable {
    private let definitionsByID: [WantFearID: WantFearDefinition]
    private let lifetimeWantsByID: [LifetimeWantID: LifetimeWantDefinition]

    /// All definitions sorted by ID.
    public let definitions: [WantFearDefinition]

    /// Lifetime-want definitions sorted by ID.
    public let lifetimeWants: [LifetimeWantDefinition]

    /// Creates a catalog and rejects duplicate IDs within each definition kind.
    public init(
        definitions: [WantFearDefinition],
        lifetimeWants: [LifetimeWantDefinition] = []
    ) throws {
        var definitionsByID: [WantFearID: WantFearDefinition] = [:]
        for definition in definitions {
            guard definitionsByID.updateValue(definition, forKey: definition.id) == nil else {
                throw WantFearCatalogError.duplicateID(definition.id)
            }
        }
        var lifetimeWantsByID: [LifetimeWantID: LifetimeWantDefinition] = [:]
        for definition in lifetimeWants {
            guard lifetimeWantsByID.updateValue(definition, forKey: definition.id) == nil else {
                throw LifetimeWantCatalogError.duplicateID(definition.id)
            }
        }
        self.definitionsByID = definitionsByID
        self.definitions = definitions.sorted { $0.id.rawValue < $1.id.rawValue }
        self.lifetimeWantsByID = lifetimeWantsByID
        self.lifetimeWants = lifetimeWants.sorted { $0.id.rawValue < $1.id.rawValue }
    }

    /// Parses a catalog from XML matching `schema/swaf.xsd`.
    ///
    /// - Throws: An XML parsing error for malformed content,
    ///   ``WantFearCatalogError`` for unknown motives or duplicate want/fear
    ///   IDs, ``WantFearDefinitionError`` for invalid wants or fears,
    ///   ``LifetimeWantCatalogError`` for duplicate lifetime-want IDs, and
    ///   ``LifetimeWantDefinitionError`` for invalid lifetime wants.
    public init(xmlData: Data) throws {
        let root = try SWAFXMLDocument.parse(xmlData)
        guard root.name == "swaf" else {
            throw SWAFXMLError.unexpectedElement(root.name, parent: "document")
        }
        try root.validate(
            attributes: SWAFXMLDocument.editorSchemaAttributes,
            children: ["entry", "lifetime-wants"]
        )
        let lifetimeWants: [LifetimeWantDefinition]
        if let container = try root.optionalChild("lifetime-wants") {
            try container.validate(attributes: [], children: ["lifetime-want"])
            lifetimeWants = try container.childElements(named: "lifetime-want")
                .map(LifetimeWantDefinition.decode(from:))
        } else {
            lifetimeWants = []
        }
        try self.init(
            definitions: try root.childElements(named: "entry").map(Self.definition(from:)),
            lifetimeWants: lifetimeWants
        )
    }

    /// Returns the definition with the specified ID, if present.
    public func definition(for id: WantFearID) -> WantFearDefinition? {
        definitionsByID[id]
    }

    /// Returns the lifetime-want definition with the specified ID, if present.
    public func lifetimeWantDefinition(for id: LifetimeWantID) -> LifetimeWantDefinition? {
        lifetimeWantsByID[id]
    }

    /// Returns lifetime wants recommended by at least one of the Sim's tags.
    ///
    /// Every definition remains selectable, whether recommended or not.
    public func recommendedLifetimeWants(for tags: Set<SWAFTag>) -> [LifetimeWantDefinition] {
        lifetimeWants.filter { !$0.recommendationTags.isDisjoint(with: tags) }
    }
}

private extension WantFearCatalog {
    static func definition(from element: SWAFXMLElement) throws -> WantFearDefinition {
        try element.validate(
            attributes: ["id", "kind", "name", "weight", "aspiration", "reward-points"],
            children: ["required-tags", "tag-weights", "motive-weights", "trigger"]
        )

        let idValue = try element.requiredAttribute("id")
        guard let id = WantFearID(idValue) else {
            throw SWAFXMLError.invalidValue(idValue, element: element.name, attribute: "id")
        }
        let kindValue = try element.requiredAttribute("kind")
        guard let kind = WantFearKind(rawValue: kindValue) else {
            throw SWAFXMLError.invalidValue(kindValue, element: element.name, attribute: "kind")
        }
        let name = try element.requiredAttribute("name")
        let aspiration = try doubleAttribute("aspiration", from: element)
        let rewardPoints = try integerAttribute("reward-points", from: element)
        let baseWeight: Double
        if element.optionalAttribute("weight") != nil {
            baseWeight = try doubleAttribute("weight", from: element)
        } else {
            baseWeight = 1
        }

        let requiredTags: Set<SWAFTag>
        if let tags = try element.optionalChild("required-tags") {
            try tags.validate(attributes: [], children: ["tag"])
            requiredTags = try Set(tags.childElements(named: "tag").map { tagElement in
                try tagElement.validate(attributes: ["value"], children: [])
                let rawValue = try tagElement.requiredAttribute("value")
                guard let tag = SWAFTag(rawValue) else {
                    throw SWAFXMLError.invalidValue(rawValue, element: tagElement.name, attribute: "value")
                }
                return tag
            })
        } else {
            requiredTags = []
        }

        var tagWeights: [SWAFTag: Double] = [:]
        if let weights = try element.optionalChild("tag-weights") {
            try weights.validate(attributes: [], children: ["tag"])
            for tagElement in weights.childElements(named: "tag") {
                try tagElement.validate(attributes: ["value", "weight"], children: [])
                let rawTag = try tagElement.requiredAttribute("value")
                guard let tag = SWAFTag(rawTag) else {
                    throw WantFearDefinitionError.invalidWeight(id)
                }
                let weight = try doubleAttribute("weight", from: tagElement)
                guard tagWeights.updateValue(weight, forKey: tag) == nil else {
                    throw WantFearDefinitionError.invalidWeight(id)
                }
            }
        }

        var motiveWeights: [MotiveType: Double] = [:]
        if let weights = try element.optionalChild("motive-weights") {
            try weights.validate(attributes: [], children: ["motive"])
            for motiveElement in weights.childElements(named: "motive") {
                try motiveElement.validate(attributes: ["name", "weight"], children: [])
                let rawMotive = try motiveElement.requiredAttribute("name")
                let motive = try motiveType(rawMotive)
                let weight = try doubleAttribute("weight", from: motiveElement)
                guard motiveWeights.updateValue(weight, forKey: motive) == nil else {
                    throw WantFearDefinitionError.invalidWeight(id)
                }
            }
        }

        return try WantFearDefinition(
            id: id,
            kind: kind,
            name: name,
            trigger: trigger(from: element.requiredChild("trigger"), id: id),
            requiredTags: requiredTags,
            baseWeight: baseWeight,
            tagWeights: tagWeights,
            motiveWeights: motiveWeights,
            aspirationPoints: aspiration,
            rewardPoints: rewardPoints
        )
    }

    static func trigger(from element: SWAFXMLElement, id: WantFearID) throws -> WantFearTrigger {
        try element.validate(
            attributes: [],
            children: ["event", "interaction-completed", "motive-below"]
        )
        guard element.children.count == 1, let child = element.children.first else {
            throw WantFearDefinitionError.invalidTrigger(id)
        }
        switch child.name {
        case "event":
            try child.validate(attributes: ["id"], children: [])
            let rawValue = try child.requiredAttribute("id")
            guard let event = GameEventID(rawValue) else {
                throw SWAFXMLError.invalidValue(rawValue, element: child.name, attribute: "id")
            }
            return .gameEvent(event)
        case "interaction-completed":
            try child.validate(attributes: ["item-definition", "interaction"], children: [])
            let itemDefinitionID: ItemDefinitionID?
            if let rawValue = child.optionalAttribute("item-definition") {
                guard let value = ItemDefinitionID(rawValue) else {
                    throw SWAFXMLError.invalidValue(rawValue, element: child.name, attribute: "item-definition")
                }
                itemDefinitionID = value
            } else {
                itemDefinitionID = nil
            }
            let interactionDefinitionID: InteractionDefinitionID?
            if let rawValue = child.optionalAttribute("interaction") {
                guard let value = InteractionDefinitionID(rawValue) else {
                    throw SWAFXMLError.invalidValue(rawValue, element: child.name, attribute: "interaction")
                }
                interactionDefinitionID = value
            } else {
                interactionDefinitionID = nil
            }
            return .interactionCompleted(
                itemDefinitionID: itemDefinitionID,
                interactionDefinitionID: interactionDefinitionID
            )
        case "motive-below":
            try child.validate(attributes: ["name", "level"], children: [])
            let rawMotive = try child.requiredAttribute("name")
            return .motiveBelow(
                try motiveType(rawMotive),
                level: try doubleAttribute("level", from: child)
            )
        default:
            throw WantFearDefinitionError.invalidTrigger(id)
        }
    }

    static func motiveType(_ rawValue: String) throws -> MotiveType {
        guard let motiveType = MotiveType(rawValue: rawValue) else {
            throw WantFearCatalogError.unknownMotive(rawValue)
        }
        return motiveType
    }

    static func doubleAttribute(_ attribute: String, from element: SWAFXMLElement) throws -> Double {
        let rawValue = try element.requiredAttribute(attribute)
        guard let value = Double(rawValue), value.isFinite else {
            throw SWAFXMLError.invalidValue(rawValue, element: element.name, attribute: attribute)
        }
        return value
    }

    static func integerAttribute(_ attribute: String, from element: SWAFXMLElement) throws -> Int {
        let rawValue = try element.requiredAttribute(attribute)
        guard let value = Int(rawValue) else {
            throw SWAFXMLError.invalidValue(rawValue, element: element.name, attribute: attribute)
        }
        return value
    }
}
