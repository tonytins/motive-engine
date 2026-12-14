import Foundation
import MotiveEngine

let packURL = URL(fileURLWithPath: "Examples/NewbieHouse/Content/base")
let source = DirectoryContentSource(directory: packURL)
let pack = try ContentPack(loadingFrom: source)
let composition = try ContentComposer.compose([pack])
let catalog = composition.catalog
