import Foundation
import MotiveEngine

let folder = URL(fileURLWithPath: "Mods/kitchen-plus")

do {
    let pack = try ContentPack(loadingFrom: DirectoryContentSource(directory: folder))
    let content = try ContentComposer.compose([pack])

    for definition in content.catalog.definitions {
        print("\(definition.id.rawValue): \(definition.identity.name)")
    }
} catch ContentPackError.invalidFile(_, let path, let reason) {
    print("Check \(path): \(reason)")
}
