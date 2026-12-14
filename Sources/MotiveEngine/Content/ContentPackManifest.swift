import Foundation

/// A stable identifier for one content pack, such as the base game or a mod.
///
/// Pack IDs prefix the item definitions they provide, as in `base:fridge`,
/// so they cannot contain `:` or whitespace.
public struct ContentPackID: StringIdentifier {
    /// The pack's identifier.
    public let rawValue: String

    /// Creates an identifier, or returns `nil` when `rawValue` is empty or
    /// contains `:` or whitespace.
    public init?(_ rawValue: String) {
        guard !rawValue.isEmpty,
              !rawValue.contains(":"),
              !rawValue.contains(where: \.isWhitespace)
        else {
            return nil
        }
        self.rawValue = rawValue
    }
}

/// The metadata that describes a content pack.
///
/// A manifest is the `pack.xml` file at the root of a pack.
public struct ContentPackManifest: Equatable, Sendable {
    /// The pack format versions this engine can read.
    public static let supportedVersions: ClosedRange<Int> = 1 ... 1

    /// The pack's stable identity.
    public let id: ContentPackID

    /// The player-facing name.
    public let name: String

    /// The version of the pack format the pack is written in.
    public let version: Int

    /// Packs that must load before this one.
    public let dependencies: [ContentPackID]

    /// Definitions from other packs that this pack deliberately replaces.
    ///
    /// Each ID is fully qualified, such as `base:fridge`, and must belong to
    /// one of the pack's dependencies.
    public let overrides: [ItemDefinitionID]

    /// Creates a validated manifest.
    ///
    /// - Throws: ``ContentPackError`` for an empty name, an unsupported format
    ///   version, a dependency on itself, duplicate dependencies or overrides,
    ///   or an override that is not qualified with another pack's ID.
    public init(
        id: ContentPackID,
        name: String,
        version: Int,
        dependencies: [ContentPackID] = [],
        overrides: [ItemDefinitionID] = []
    ) throws {
        guard !name.isEmpty else {
            throw ContentPackError.invalidManifest(id, reason: "The name must not be empty.")
        }
        guard Self.supportedVersions.contains(version) else {
            throw ContentPackError.unsupportedVersion(id, version: version)
        }
        guard !dependencies.contains(id) else {
            throw ContentPackError.invalidManifest(id, reason: "A pack cannot depend on itself.")
        }
        guard Set(dependencies).count == dependencies.count else {
            throw ContentPackError.invalidManifest(id, reason: "Dependencies must be unique.")
        }
        guard Set(overrides).count == overrides.count else {
            throw ContentPackError.invalidManifest(id, reason: "Overrides must be unique.")
        }
        for definitionID in overrides {
            guard let owner = definitionID.packID, owner != id else {
                throw ContentPackError.invalidOverride(id, definitionID: definitionID)
            }
        }

        self.id = id
        self.name = name
        self.version = version
        self.dependencies = dependencies
        self.overrides = overrides
    }

    /// Parses and validates a `pack.xml` manifest.
    ///
    /// - Throws: An XML parsing error for malformed content, or
    ///   ``ContentPackError`` for invalid values.
    public init(xmlData: Data) throws {
        let element = try XMLContentDocument.parse(xmlData)
        guard element.name == "pack" else {
            throw XMLContentError.unexpectedElement(element.name, parent: "document")
        }
        try element.validate(
            attributes: Set(["id", "name", "version"]).union(XMLContentElement.editorSchemaAttributes),
            children: ["dependencies", "overrides"]
        )

        let dependencies: [ContentPackID]
        if let container = try element.optionalChild("dependencies") {
            try container.validate(attributes: [], children: ["pack"])
            dependencies = try container.childElements(named: "pack").map { dependency in
                try dependency.validate(attributes: ["id"], children: [])
                return try Self.packID(dependency.requiredAttribute("id"), element: dependency.name)
            }
        } else {
            dependencies = []
        }

        let overrides: [ItemDefinitionID]
        if let container = try element.optionalChild("overrides") {
            try container.validate(attributes: [], children: ["item"])
            overrides = try container.childElements(named: "item").map { item in
                try item.validate(attributes: ["id"], children: [])
                let rawValue = try item.requiredAttribute("id")
                guard let definitionID = ItemDefinitionID(rawValue) else {
                    throw XMLContentError.invalidValue(rawValue, element: item.name, attribute: "id")
                }
                return definitionID
            }
        } else {
            overrides = []
        }

        let rawVersion = try element.requiredAttribute("version")
        guard let version = Int(rawVersion) else {
            throw XMLContentError.invalidValue(rawVersion, element: element.name, attribute: "version")
        }
        try self.init(
            id: Self.packID(try element.requiredAttribute("id"), element: element.name),
            name: try element.requiredAttribute("name"),
            version: version,
            dependencies: dependencies,
            overrides: overrides
        )
    }

    private static func packID(_ rawValue: String, element: String) throws -> ContentPackID {
        guard let id = ContentPackID(rawValue) else {
            throw XMLContentError.invalidValue(rawValue, element: element, attribute: "id")
        }
        return id
    }
}

extension ItemDefinitionID {
    /// The pack named before `:` in a qualified ID, such as `base` in `base:fridge`.
    var packID: ContentPackID? {
        guard let separator = rawValue.firstIndex(of: ":") else {
            return nil
        }
        return ContentPackID(String(rawValue[..<separator]))
    }
}

/// An invalid content pack, or packs that cannot be loaded together.
public enum ContentPackError: Error, Equatable, Sendable {
    /// The manifest has an invalid value.
    case invalidManifest(ContentPackID, reason: String)

    /// The pack is written in a format version this engine cannot read.
    case unsupportedVersion(ContentPackID, version: Int)

    /// An override is unqualified, names the pack itself, or is not declared
    /// in the manifest.
    case invalidOverride(ContentPackID, definitionID: ItemDefinitionID)

    /// A declared override targets a pack that is not a dependency, or a
    /// definition that the target pack does not provide.
    case overrideTargetMissing(ContentPackID, definitionID: ItemDefinitionID)

    /// A declared override is never defined by the pack.
    case overrideNotDefined(ContentPackID, definitionID: ItemDefinitionID)

    /// Two packs use the same ID.
    case duplicatePack(ContentPackID)

    /// A pack depends on a pack that was not supplied.
    case missingDependency(ContentPackID, dependency: ContentPackID)

    /// Packs depend on each other in a cycle.
    case dependencyCycle([ContentPackID])

    /// A pack file is missing, malformed, or fails to compile.
    case invalidFile(ContentPackID?, path: String, reason: String)

    /// A file path is absolute or leaves the pack's folder.
    case invalidPath(String)
}
