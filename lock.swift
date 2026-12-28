import CoreGraphics
import Foundation
let d = CGSessionCopyCurrentDictionary() as? [String: Any] ?? [:]
print("SESSION", d.filter{ !$0.key.lowercased().contains("name") })
