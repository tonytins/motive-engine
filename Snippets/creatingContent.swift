// snippet.hide
import Foundation
import MotiveEngine

let packURL = URL(fileURLWithPath: "Examples/NewbieHouse/Content/base")
// snippet.show

// snippet.source
let source = DirectoryContentSource(directory: packURL)
// snippet.end

// snippet.compose
let pack = try ContentPack(loadingFrom: source)
let composition = try ContentComposer.compose([pack])
let catalog = composition.catalog
// snippet.end
