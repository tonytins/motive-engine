import Foundation

/// The starting point for one lot: its size, where items go, the Sims who
/// live there, and optional directed relationship values.
///
/// Items are placed by qualified definition ID, such as `base:fridge`, so a
/// layout works with whatever content packs a game loads. A layout is the
/// editable source a game or modder writes; it is not a save of a running
/// simulation.
///
/// The XML form is described by `schema/lot.xsd`.
public struct LotLayout: Equatable, Sendable {
    /// One item placed on the lot.
    public struct ItemPlacement: Equatable, Sendable {
        /// The placed instance's identity.
        public let id: ItemInstanceID

        /// The content the item uses.
        public let definitionID: ItemDefinitionID

        /// Where the item sits.
        public let position: GridPosition

        /// Creates a placement.
        public init(id: ItemInstanceID, definitionID: ItemDefinitionID, position: GridPosition) {
            self.id = id
            self.definitionID = definitionID
            self.position = position
        }
    }

    /// One Sim who starts on the lot.
    public struct SimPlacement: Equatable, Sendable {
        /// The Sim's identity.
        public let id: SimID

        /// The name players see. The engine itself doesn't use it.
        public let name: String

        /// Where the Sim starts.
        public let position: GridPosition

        /// The Sim's starting motive levels.
        public let motives: MotiveLevels

        /// Creates a Sim placement.
        public init(id: SimID, name: String, position: GridPosition, motives: MotiveLevels) {
            self.id = id
            self.name = name
            self.position = position
            self.motives = motives
        }
    }

    /// The lot's grid size.
    public let size: GridSize

    /// The household every Sim on the lot belongs to, if any.
    public let householdID: HouseholdID?

    /// Item placements, in the order written.
    public let items: [ItemPlacement]

    /// Sims, in the order written.
    public let sims: [SimPlacement]

    /// Directed relationship values, in the order written.
    public let relationships: [SimRelationship]

    /// Creates a validated layout.
    ///
    /// Positions are checked against the size, and Sims against items, when
    /// the layout becomes a ``SimulationState``.
    ///
    /// - Throws: ``LotLayoutError`` for a size that isn't positive, duplicate
    ///   item or Sim IDs, duplicate relationship pairs, missing relationship
    ///   Sims, or an empty Sim name.
    public init(
        size: GridSize,
        householdID: HouseholdID? = nil,
        items: [ItemPlacement],
        sims: [SimPlacement],
        relationships: [SimRelationship] = []
    ) throws {
        guard size.width > 0, size.height > 0 else {
            throw LotLayoutError.invalidSize
        }
        var itemIDs: Set<ItemInstanceID> = []
        for item in items where !itemIDs.insert(item.id).inserted {
            throw LotLayoutError.duplicateItem(item.id)
        }
        var simIDs: Set<SimID> = []
        for sim in sims {
            guard simIDs.insert(sim.id).inserted else {
                throw LotLayoutError.duplicateSim(sim.id)
            }
            guard !sim.name.isEmpty else {
                throw LotLayoutError.emptyName(sim.id)
            }
        }
        for relationship in relationships {
            guard simIDs.contains(relationship.fromSimID) else {
                throw LotLayoutError.missingRelationshipSim(relationship.fromSimID)
            }
            guard simIDs.contains(relationship.toSimID) else {
                throw LotLayoutError.missingRelationshipSim(relationship.toSimID)
            }
        }
        var relationshipPairs: Set<SimRelationshipPair> = []
        for relationship in relationships {
            let pair = SimRelationshipPair(
                fromSimID: relationship.fromSimID,
                toSimID: relationship.toSimID
            )
            guard relationshipPairs.insert(pair).inserted else {
                throw LotLayoutError.duplicateRelationshipPair(
                    from: relationship.fromSimID,
                    to: relationship.toSimID
                )
            }
        }

        self.size = size
        self.householdID = householdID
        self.items = items
        self.sims = sims
        self.relationships = relationships
    }

    /// Parses and validates a layout from XML matching `schema/lot.xsd`.
    ///
    /// An omitted version means version 1. The relationships section requires
    /// version 2; unsupported versions are rejected.
    ///
    /// - Throws: An XML parsing error for malformed content, ``LotLayoutError``
    ///   for invalid values or an unknown motive name, and ``MotiveLevelsError``
    ///   for missing or non-finite motive levels.
    public init(xmlData: Data) throws {
        let root = try XMLContentDocument.parse(xmlData)
        guard root.name == "lot" else {
            throw XMLContentError.unexpectedElement(root.name, parent: "document")
        }
        try root.validate(
            attributes: Set(["width", "height", "household", "version"]).union(
                XMLContentElement.editorSchemaAttributes),
            children: ["items", "sims", "relationships"]
        )

        let version: Int
        if let rawVersion = root.optionalAttribute("version") {
            guard let parsedVersion = Int(rawVersion) else {
                throw XMLContentError.invalidValue(
                    rawVersion,
                    element: root.name,
                    attribute: "version"
                )
            }
            guard (1...2).contains(parsedVersion) else {
                throw LotLayoutError.unsupportedVersion(parsedVersion)
            }
            version = parsedVersion
        } else {
            version = 1
        }

        let rawWidth = try root.requiredAttribute("width")
        let width = try Self.integer(rawWidth, element: root.name, attribute: "width")
        let rawHeight = try root.requiredAttribute("height")
        let height = try Self.integer(rawHeight, element: root.name, attribute: "height")
        let householdID: HouseholdID?
        if let rawHouseholdID = root.optionalAttribute("household") {
            householdID = try Self.identifier(
                HouseholdID.self,
                rawValue: rawHouseholdID,
                element: root.name,
                attribute: "household"
            )
        } else {
            householdID = nil
        }

        let itemsElement = try root.requiredChild("items")
        try itemsElement.validate(attributes: [], children: ["item"])
        let items = try itemsElement.childElements(named: "item").map { item in
            try item.validate(attributes: ["id", "definition", "x", "y"], children: [])
            return ItemPlacement(
                id: try Self.identifier(
                    ItemInstanceID.self,
                    rawValue: item.requiredAttribute("id"),
                    element: item.name,
                    attribute: "id"
                ),
                definitionID: try Self.identifier(
                    ItemDefinitionID.self,
                    rawValue: item.requiredAttribute("definition"),
                    element: item.name,
                    attribute: "definition"
                ),
                position: try Self.position(from: item)
            )
        }

        let simsElement = try root.requiredChild("sims")
        try simsElement.validate(attributes: [], children: ["sim"])
        let sims = try simsElement.childElements(named: "sim").map { sim in
            try sim.validate(
                attributes: ["id", "name", "x", "y", "relationship"],
                children: ["motives"]
            )
            let id: SimID = try Self.identifier(
                SimID.self,
                rawValue: sim.requiredAttribute("id"),
                element: sim.name,
                attribute: "id"
            )
            let motivesElement = try sim.requiredChild("motives")
            if let rawRelationship = sim.optionalAttribute("relationship") {
                guard let relationship = Double(rawRelationship), relationship.isFinite else {
                    throw XMLContentError.invalidValue(
                        rawRelationship,
                        element: sim.name,
                        attribute: "relationship"
                    )
                }
            }
            return SimPlacement(
                id: id,
                name: try sim.requiredAttribute("name"),
                position: try Self.position(from: sim),
                motives: try Self.motiveLevels(Self.motiveValues(from: motivesElement), for: id)
            )
        }

        let relationshipsElement = try root.optionalChild("relationships")
        if version == 1, relationshipsElement != nil {
            throw LotLayoutError.relationshipsRequireVersion2
        }
        let relationships: [SimRelationship] =
            try relationshipsElement.map { element in
                try element.validate(attributes: [], children: ["relationship"])
                return try element.childElements(named: "relationship").map { relationship in
                    try relationship.validate(
                        attributes: ["from", "to", "value"],
                        children: []
                    )
                    let fromSimID = try Self.identifier(
                        SimID.self,
                        rawValue: relationship.requiredAttribute("from"),
                        element: relationship.name,
                        attribute: "from"
                    )
                    let toSimID = try Self.identifier(
                        SimID.self,
                        rawValue: relationship.requiredAttribute("to"),
                        element: relationship.name,
                        attribute: "to"
                    )
                    guard fromSimID != toSimID else {
                        throw LotLayoutError.selfRelationship(fromSimID)
                    }
                    let rawValue = try relationship.requiredAttribute("value")
                    guard let value = Double(rawValue),
                        value.isFinite,
                        (0...100).contains(value)
                    else {
                        throw XMLContentError.invalidValue(
                            rawValue,
                            element: relationship.name,
                            attribute: "value"
                        )
                    }
                    return try SimRelationship(from: fromSimID, to: toSimID, value: value)
                }
            } ?? []

        try self.init(
            size: GridSize(width: width, height: height),
            householdID: householdID,
            items: items,
            sims: sims,
            relationships: relationships
        )
    }

    /// Builds a validated world from the layout.
    ///
    /// Every Sim starts standing, on the lot, in the layout's household.
    ///
    /// - Parameters:
    ///   - lotID: The identity to give the lot.
    ///   - catalog: The content the placements refer to.
    ///   - missingContent: Whether a placement whose definition isn't in the
    ///     catalog is an error (the default) or is skipped and reported.
    /// - Throws: `LotLayoutError.missingDefinition` under `.reject`, and
    ///   ``LotStateError``, ``HouseholdStateError``, or ``SimulationStateError`` when
    ///   positions fall outside the lot or Sims overlap.
    public func makeState(
        lotID: LotID,
        catalog: ItemDefinitionCatalog,
        missingContent: MissingContentPolicy = .reject
    ) throws -> LotLayoutResult {
        var placedItems: [PlacedItem] = []
        var skippedItems: [ItemPlacement] = []
        for item in items {
            guard catalog.definition(for: item.definitionID) != nil else {
                guard missingContent == .skip else {
                    throw LotLayoutError.missingDefinition(item.definitionID)
                }
                skippedItems.append(item)
                continue
            }
            placedItems.append(
                PlacedItem(id: item.id, definitionID: item.definitionID, position: item.position))
        }

        let simStates = sims.map {
            SimStateData(
                id: $0.id, motives: $0.motives, posture: .standing, currentLotID: lotID,
                position: $0.position)
        }
        let households =
            try householdID.map {
                [try HouseholdState(id: $0, memberIDs: sims.map(\.id))]
            } ?? []
        let state = try SimulationState(
            sims: simStates,
            households: households,
            lots: [LotState(id: lotID, bounds: size, placedItems: placedItems)],
            relationships: relationships
        )
        return LotLayoutResult(state: state, skippedItems: skippedItems)
    }

    private static func motiveLevels(_ values: [String: Double], for simID: SimID) throws
        -> MotiveLevels
    {
        var levels: [MotiveType: Double] = [:]
        for (name, value) in values {
            guard let motiveType = MotiveType(rawValue: name) else {
                throw LotLayoutError.unknownMotive(simID: simID, motive: name)
            }
            levels[motiveType] = value
        }
        return try MotiveLevels(levels: levels)
    }

    private static func motiveValues(from element: XMLContentElement) throws -> [String: Double] {
        try element.validate(attributes: [], children: ["motive"])
        var values: [String: Double] = [:]
        for motive in element.childElements(named: "motive") {
            try motive.validate(attributes: ["name", "level"], children: [])
            let name = try motive.requiredAttribute("name")
            let rawLevel = try motive.requiredAttribute("level")
            guard let level = Double(rawLevel) else {
                throw XMLContentError.invalidValue(
                    rawLevel, element: motive.name, attribute: "level")
            }
            guard values.updateValue(level, forKey: name) == nil else {
                throw XMLContentError.duplicateElement(name, parent: element.name)
            }
        }
        return values
    }

    private static func position(from element: XMLContentElement) throws -> GridPosition {
        let rawX = try element.requiredAttribute("x")
        let x = try integer(rawX, element: element.name, attribute: "x")
        let rawY = try element.requiredAttribute("y")
        let y = try integer(rawY, element: element.name, attribute: "y")
        return GridPosition(x: x, y: y)
    }

    private static func integer(_ rawValue: String, element: String, attribute: String) throws
        -> Int
    {
        guard let value = Int(rawValue) else {
            throw XMLContentError.invalidValue(rawValue, element: element, attribute: attribute)
        }
        return value
    }

    private static func identifier<ID: StringIdentifier>(
        _ type: ID.Type,
        rawValue: String,
        element: String,
        attribute: String
    ) throws -> ID {
        guard let identifier = ID(rawValue) else {
            throw XMLContentError.invalidValue(rawValue, element: element, attribute: attribute)
        }
        return identifier
    }
}

/// What to do with a layout placement whose content isn't loaded.
public enum MissingContentPolicy: Equatable, Sendable {
    /// Building the world fails.
    case reject

    /// The placement is left off the lot and reported in the result.
    case skip
}

/// A world built from a lot layout.
public struct LotLayoutResult: Equatable, Sendable {
    /// The validated world.
    public let state: SimulationState

    /// Placements left off because their content isn't loaded. Always empty
    /// under `MissingContentPolicy.reject`.
    public let skippedItems: [LotLayout.ItemPlacement]
}

/// An invalid lot layout.
public enum LotLayoutError: Error, Equatable, Sendable {
    /// A lot layout uses a version newer than or otherwise unsupported by this reader.
    case unsupportedVersion(Int)

    /// The relationships section requires lot layout version 2.
    case relationshipsRequireVersion2

    /// The width or height isn't positive.
    case invalidSize

    /// Two items use the same ID.
    case duplicateItem(ItemInstanceID)

    /// Two Sims use the same ID.
    case duplicateSim(SimID)

    /// A relationship refers to a Sim not listed in this layout.
    case missingRelationshipSim(SimID)

    /// Two relationship values use the same directed pair.
    case duplicateRelationshipPair(from: SimID, to: SimID)

    /// A Sim cannot have a relationship value toward itself.
    case selfRelationship(SimID)

    /// A Sim's name is empty.
    case emptyName(SimID)

    /// A Sim's motives name a motive the engine doesn't define.
    case unknownMotive(simID: SimID, motive: String)

    /// A placement's definition isn't in the catalog.
    case missingDefinition(ItemDefinitionID)
}
