/// Problems the example reports before or while setting up the simulation.
enum NewbieHouseError: Error {
    case missingResource(String)
    case invalidIdentifier(String)
    case missingSim(String)
    case unsupportedSimCount(Int)
    case missingSWAFDefinition(String)
    case packFailedToLoad(folder: String, reason: String)
}

extension NewbieHouseError: CustomStringConvertible {
    /// A message the command prints before exiting with a failure code.
    var description: String {
        switch self {
        case let .missingResource(name):
            return "the bundled resource \"\(name)\" is missing"
        case let .invalidIdentifier(rawValue):
            return "\"\(rawValue)\" is not a valid engine identifier"
        case let .missingSim(simID):
            return "no Sim \"\(simID)\" is in the simulation"
        case let .unsupportedSimCount(count):
            return "the example needs exactly two Sims, but the lot has \(count)"
        case let .missingSWAFDefinition(rawValue):
            return "swaf.xml has no definition named \"\(rawValue)\""
        case let .packFailedToLoad(folder, reason):
            return "the content pack at \(folder) failed to load: \(reason)"
        }
    }
}
