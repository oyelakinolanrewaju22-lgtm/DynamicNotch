import CoreGraphics
import Foundation
for w in CGWindowListCopyWindowInfo([.optionAll],kCGNullWindowID) as! [[String:Any]] where (w["kCGWindowOwnerName"] as? String ?? "").contains("Notification") {
 let b=w["kCGWindowBounds"] as! [String:Any]
 print("   CG pid",w["kCGWindowOwnerPID"]!,"on",w["kCGWindowIsOnscreen"] ?? 0,"alpha",w["kCGWindowAlpha"]!,"layer",w["kCGWindowLayer"]!,"x",b["X"]!,"y",b["Y"]!,"w",b["Width"]!,"h",b["Height"]!)
}
