import MotiveEngine

let allLevels = Dictionary(uniqueKeysWithValues:
    MotiveType.allCases.map { ($0, 50.0) }
)
let levels = try MotiveLevels(levels: allLevels)

let decayRates = try MotiveDecayRates(
    ratesPerSecond: Dictionary(uniqueKeysWithValues:
        MotiveType.allCases.map { ($0, 0.01) }
    )
)

let nextLevels = try MotiveSystem.decay(
    levels,
    using: decayRates,
    overSeconds: 1
)
