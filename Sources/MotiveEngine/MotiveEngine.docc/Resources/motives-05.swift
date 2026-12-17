import MotiveEngine

let levels = try MotiveLevels(levels: [
    .hunger: 60,
    .energy: 80,
    .hygiene: 75,
    .bladder: 55,
    .social: 70,
    .fun: 65,
])

let decayRates = try MotiveDecayRates(ratesPerSecond: [
    .hunger: 0.30,
    .energy: 0.15,
    .hygiene: 0.20,
    .bladder: 0.35,
    .social: 0.10,
    .fun: 0.25,
])

let aMinuteLater = try MotiveSystem.decay(
    levels,
    using: decayRates,
    overSeconds: 60
)

let need = aMinuteLater.lowest
print("\(need.motiveType) needs attention at \(need.level)")

let relieved = try MotiveSystem.fulfill(
    aMinuteLater,
    with: [MotiveSignal(motiveType: .bladder, strengthPerSecond: 3)],
    overSeconds: 20
)
print("bladder is back to \(relieved.level(for: .bladder))")
