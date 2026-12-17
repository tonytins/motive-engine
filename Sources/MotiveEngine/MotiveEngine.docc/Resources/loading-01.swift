import Foundation
import MotiveEngine

let folder = URL(fileURLWithPath: "Mods/kitchen-plus")
let pack = try ContentPack(loadingFrom: DirectoryContentSource(directory: folder))
