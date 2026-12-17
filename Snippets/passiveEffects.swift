// snippet.hide
import MotiveEngine

struct InvalidIdentifier: Error {
    let text: String
}

func identifier<ID: StringIdentifier>(_ text: String) throws -> ID {
    guard let id = ID(text) else {
        throw InvalidIdentifier(text: text)
    }
    return id
}

let bobID: SimID = try identifier("bob")
let bettyID: SimID = try identifier("betty")
let lotID: LotID = try identifier("home")
let tvDefinitionID: ItemDefinitionID = try identifier("television")
let tvID: ItemInstanceID = try identifier("living-room-tv")
let watchID: InteractionDefinitionID = try identifier("watch")
let comfortable = try MotiveLevels(
    levels: Dictionary(uniqueKeysWithValues: MotiveType.allCases.map { ($0, 70.0) })
)
let tv = try ItemDefinition(
    id: tvDefinitionID,
    identity: ItemIdentity(name: "Television", itemTypes: .recreation),
    signals: [],
    interactions: [
        try InteractionDefinition(
            id: watchID,
            name: "Watch TV",
            advertisedBenefits: [MotiveBenefit(motiveType: .fun, expectedStrengthPerSecond: 1)],
            motiveEffects: [MotiveSignal(motiveType: .fun, strengthPerSecond: 1)],
            durationSeconds: 20
        )
    ]
)
let catalog = try ItemDefinitionCatalog(definitions: [tv])
let world = try SimulationState(
    sims: [
        SimStateData(
            id: bobID, motives: comfortable, posture: .standing,
            currentLotID: lotID, position: GridPosition(x: 0, y: 0)),
        SimStateData(
            id: bettyID, motives: comfortable, posture: .standing,
            currentLotID: lotID, position: GridPosition(x: 3, y: 0)),
    ],
    households: [],
    lots: [
        try LotState(
            id: lotID,
            bounds: GridSize(width: 6, height: 6),
            placedItems: [
                PlacedItem(id: tvID, definitionID: tvDefinitionID, position: GridPosition(x: 2, y: 4))
            ])
    ]
)
let decayRates = try MotiveDecayRates(ratesPerSecond: [
    .hunger: 0.30, .energy: 0.15, .hygiene: 0.20,
    .bladder: 0.35, .social: 0.10, .fun: 0.25,
])
// snippet.show

// snippet.ambient
let ambience = try AmbientBuffRule(id: try identifier("ambience"), radius: 2)
// snippet.end

// snippet.rule
struct CozyHomeRule: BuffRule {
    let id: BuffID

    func signals(in context: BuffContext) -> [MotiveSignal] {
        guard context.lot != nil, context.sim.motives.level(for: .energy) < 80 else {
            return []
        }
        return [MotiveSignal(motiveType: .fun, strengthPerSecond: 0.1)]
    }
}

let buffRules = try BuffRuleSet(rules: [
    ambience,
    CozyHomeRule(id: try identifier("cozy-home")),
])
// snippet.end

// snippet.session
var session = try SimulationSession(
    state: world,
    itemCatalog: catalog,
    motiveDecayRates: decayRates,
    buffRules: buffRules
)
// snippet.end

// snippet.timed
let goodMood = try TimedBuff(
    id: try identifier("good-mood"),
    signals: [MotiveSignal(motiveType: .fun, strengthPerSecond: 0.5)],
    durationSeconds: 30
)
let result = try session.step(
    bySeconds: 1,
    commands: [.applyBuff(simID: bobID, buff: goodMood)]
)
// snippet.end

// snippet.events
for event in result.events {
    switch event {
    case .buffsApplied(let simID, let effects):
        print("\(simID.rawValue) feels \(effects.map(\.buffID.rawValue))")
    case .timedBuffApplied(let simID, let buff):
        print("\(simID.rawValue) gets \(buff.id.rawValue) for \(buff.remainingSeconds) seconds")
    case .timedBuffExpired(let simID, let buffID):
        print("\(simID.rawValue) loses \(buffID.rawValue)")
    default:
        break
    }
}
// snippet.end
