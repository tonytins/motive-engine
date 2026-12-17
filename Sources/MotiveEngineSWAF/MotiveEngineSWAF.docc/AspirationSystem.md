# ``MotiveEngineSWAF/AspirationSystem``

## Topics

### Filling the Board

- ``reroll(_:catalog:motives:)``

### Scoring Entries

- ``observe(_:events:catalog:motives:)``
- ``report(_:to:target:catalog:motives:)``
- ``fulfill(_:in:catalog:motives:)``

### Managing Entries

- ``lock(_:in:)``
- ``unlock(_:in:)``
- ``setTarget(_:for:in:catalog:)``
- ``cancel(_:in:)``

### Passing Time

- ``advance(_:bySeconds:)``
- ``decay(_:ratePerSecond:overSeconds:)``

### Recording Memories

- ``recordMemory(_:in:)``
