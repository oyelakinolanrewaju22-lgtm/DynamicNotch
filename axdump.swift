import AppKit
import ApplicationServices
func a(_ e: AXUIElement,_ n: String)->CFTypeRef?{var v:CFTypeRef?;return AXUIElementCopyAttributeValue(e,n as CFString,&v) == .success ? v:nil}
func dump(_ e: AXUIElement,_ d:Int){ if d>12 {return}
 let s=["AXRole","AXSubrole","AXIdentifier","AXDescription","AXValue","AXTitle"].compactMap{k in (a(e,k) as? String).map{"\(k)=\($0.prefix(80))"}}.joined(separator:" ")
 print(String(repeating:"  ",count:d)+s)
 for c in a(e,"AXChildren") as? [AXUIElement] ?? [] {dump(c,d+1)} }
print("trusted",AXIsProcessTrusted())
for app in NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.notificationcenterui"){
 let e=AXUIElementCreateApplication(app.processIdentifier)
 var v:CFTypeRef?; let r=AXUIElementCopyAttributeValue(e,"AXWindows" as CFString,&v)
 let w=(v as? [AXUIElement]) ?? []; print("pid",app.processIdentifier,"err",r.rawValue,"windows",w.count)
 for x in w{dump(x,1)} }
