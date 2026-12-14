import Foundation

/// The decoded `items.xml` file of a content pack.
///
/// Motive values are per-second rates. An interaction's `script` names a
/// file in the pack's `scripts` folder without its `.rob` extension.
struct ItemContentFile {
    struct ItemEntry {
        let id: ItemDefinitionID
        let name: String
        let modifiers: [ItemModifier]
        let blocking: Bool?
        let capacity: Int?
        let signals: [String: Double]?
        let interactions: [InteractionEntry]?
    }

    struct InteractionEntry {
        let id: InteractionDefinitionID
        let name: String
        let duration: Double
        let advertises: [String: Double]?
        let effects: [String: Double]?
        let posture: SimPosture?
        let script: String?
    }

    let items: [ItemEntry]

    static func parse(_ data: Data) throws -> ItemContentFile {
        let root = try XMLContentDocument.parse(data)
        guard root.name == "items" else {
            throw XMLContentError.unexpectedElement(root.name, parent: "document")
        }
        try root.validate(attributes: XMLContentElement.editorSchemaAttributes, children: ["item"])
        return ItemContentFile(items: try root.childElements(named: "item").map(parseItem))
    }

    /// Builds definitions, resolving each script name with `script(named:)`.
    ///
    /// Definition IDs are returned as written; the composer qualifies them.
    func definitions(
        script: (String) throws -> InteractionScript
    ) throws -> [ItemDefinition] {
        try items.map { item in
            try ItemDefinition(
                id: item.id,
                identity: ItemIdentity(name: item.name, itemTypes: item.modifiers, isBlocking: item.blocking),
                signals: Self.signals(item.signals),
                interactions: (item.interactions ?? []).map { interaction in
                    try InteractionDefinition(
                        id: interaction.id,
                        name: interaction.name,
                        advertisedBenefits: Self.signals(interaction.advertises).map {
                            MotiveBenefit(motiveType: $0.motiveType, expectedStrengthPerSecond: $0.strengthPerSecond)
                        },
                        motiveEffects: Self.signals(interaction.effects),
                        durationSeconds: interaction.duration,
                        requirements: InteractionRequirements(requiredPosture: interaction.posture),
                        script: interaction.script.map(script)
                    )
                },
                interactionCapacity: item.capacity ?? 1
            )
        }
    }

    /// Converts a motive-to-rate map into signals in ``MotiveType`` order.
    private static func signals(_ rates: [String: Double]?) throws -> [MotiveSignal] {
        guard let rates else {
            return []
        }
        for name in rates.keys where MotiveType(rawValue: name) == nil {
            throw ItemContentError.unknownMotive(name)
        }
        return MotiveType.allCases.compactMap { motiveType in
            rates[motiveType.rawValue].map { MotiveSignal(motiveType: motiveType, strengthPerSecond: $0) }
        }
    }

    private static func parseItem(_ element: XMLContentElement) throws -> ItemEntry {
        try element.validate(
            attributes: ["id", "name", "blocking", "capacity"],
            children: ["modifiers", "signals", "interactions"]
        )
        let rawID = try element.requiredAttribute("id")
        guard let id = ItemDefinitionID(rawID) else {
            throw XMLContentError.invalidValue(rawID, element: element.name, attribute: "id")
        }

        let modifiersElement = try element.requiredChild("modifiers")
        try modifiersElement.validate(attributes: [], children: ["modifier"])
        let modifiers = try modifiersElement.childElements(named: "modifier").map { modifier in
            try modifier.validate(attributes: [], children: [], allowsText: true)
            guard let value = ItemModifier(rawValue: modifier.textValue()) else {
                throw XMLContentError.invalidTextValue(modifier.textValue(), element: modifier.name)
            }
            return value
        }

        let signals = try element.optionalChild("signals").map(parseRates)
        let interactions = try element.optionalChild("interactions").map { container in
            try container.validate(attributes: [], children: ["interaction"])
            return try container.childElements(named: "interaction").map(parseInteraction)
        }

        return ItemEntry(
            id: id,
            name: try element.requiredAttribute("name"),
            modifiers: modifiers,
            blocking: try element.optionalAttribute("blocking").map {
                try parseBoolean($0, element: element.name, attribute: "blocking")
            },
            capacity: try element.optionalAttribute("capacity").map {
                try parseInteger($0, element: element.name, attribute: "capacity")
            },
            signals: signals,
            interactions: interactions
        )
    }

    private static func parseInteraction(_ element: XMLContentElement) throws -> InteractionEntry {
        try element.validate(
            attributes: ["id", "name", "duration", "posture", "script"],
            children: ["advertises", "effects"]
        )
        let rawID = try element.requiredAttribute("id")
        guard let id = InteractionDefinitionID(rawID) else {
            throw XMLContentError.invalidValue(rawID, element: element.name, attribute: "id")
        }
        let rawDuration = try element.requiredAttribute("duration")
        guard let duration = Double(rawDuration) else {
            throw XMLContentError.invalidValue(rawDuration, element: element.name, attribute: "duration")
        }
        let posture = try element.optionalAttribute("posture").map { rawValue in
            guard let posture = SimPosture(rawValue: rawValue) else {
                throw XMLContentError.invalidValue(rawValue, element: element.name, attribute: "posture")
            }
            return posture
        }

        return InteractionEntry(
            id: id,
            name: try element.requiredAttribute("name"),
            duration: duration,
            advertises: try element.optionalChild("advertises").map(parseRates),
            effects: try element.optionalChild("effects").map(parseRates),
            posture: posture,
            script: element.optionalAttribute("script")
        )
    }

    private static func parseRates(_ element: XMLContentElement) throws -> [String: Double] {
        try element.validate(attributes: [], children: ["motive"])
        var rates: [String: Double] = [:]
        for motive in element.childElements(named: "motive") {
            try motive.validate(attributes: ["name", "rate"], children: [])
            let name = try motive.requiredAttribute("name")
            let rawRate = try motive.requiredAttribute("rate")
            guard let rate = Double(rawRate) else {
                throw XMLContentError.invalidValue(rawRate, element: motive.name, attribute: "rate")
            }
            guard rates.updateValue(rate, forKey: name) == nil else {
                throw XMLContentError.duplicateElement(name, parent: element.name)
            }
        }
        return rates
    }

    private static func parseBoolean(
        _ rawValue: String,
        element: String,
        attribute: String
    ) throws -> Bool {
        switch rawValue {
        case "true":
            true
        case "false":
            false
        default:
            throw XMLContentError.invalidValue(rawValue, element: element, attribute: attribute)
        }
    }

    private static func parseInteger(
        _ rawValue: String,
        element: String,
        attribute: String
    ) throws -> Int {
        guard let value = Int(rawValue) else {
            throw XMLContentError.invalidValue(rawValue, element: element, attribute: attribute)
        }
        return value
    }
}

/// An invalid value in a pack's item content.
enum ItemContentError: Error, Equatable, CustomStringConvertible {
    case unknownMotive(String)

    var description: String {
        switch self {
        case let .unknownMotive(name):
            "Unknown motive '\(name)'."
        }
    }
}
