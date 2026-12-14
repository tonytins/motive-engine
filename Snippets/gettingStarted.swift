// snippet.hide
import MotiveEngine

let allLevels = Dictionary(uniqueKeysWithValues:
    MotiveType.allCases.map { ($0, 50.0) }
)
// snippet.show

// snippet.levels
let levels = try MotiveLevels(levels: allLevels)
// snippet.end

// snippet.decay
let decayRates = try MotiveDecayRates(
    ratesPerSecond: Dictionary(uniqueKeysWithValues:
        MotiveType.allCases.map { ($0, 0.01) }
    )
)
// snippet.end

// snippet.advance
let nextLevels = try MotiveSystem.decay(
    levels,
    using: decayRates,
    overSeconds: 1
)
// snippet.end
