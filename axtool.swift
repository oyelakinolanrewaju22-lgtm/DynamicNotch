import AppKit
import ApplicationServices
func a(_ e: AXUIElement,_ n: String)->CFTypeRef?{var v:CFTypeRef?;return AXUIElementCopyAttributeValue(e,n as CFString,&v) == .success ? v:nil}
func kids(_ e: AXUIElement)->[AXUIElement]{a(e,"AXChildren") as? [AXUIElement] ?? []}
func all(_ e: AXUIElement,_ d:Int=0)->[AXUIElement]{d>12 ? []:[e]+kids(e).flatMap{all($0,d+1)}}
func acts(_ e: AXUIElement)->[String]{var n:CFArray?;AXUIElementCopyActionNames(e,&n);return n as? [String] ?? []}
func pos(_ e: AXUIElement)->String{guard let v=a(e,"AXPosition") else{return "?"};var p=CGPoint.zero;AXValueGetValue(v as! AXValue,.cgPoint,&p);return "\(Int(p.x)),\(Int(p.y))"}
let mode=CommandLine.arguments[1]
if mode=="clock" { for id in ["com.apple.controlcenter","com.apple.systemuiserver"] { for r in NSRunningApplication.runningApplications(withBundleIdentifier:id){
  let e=AXUIElementCreateApplication(r.processIdentifier); if let m=a(e,"AXExtrasMenuBar"){ for x in kids(m as! AXUIElement){ if (a(x,"AXIdentifier") as? String)=="com.apple.menuextra.clock"{print("clock press",AXUIElementPerformAction(x,"AXPress" as CFString).rawValue)}}}}}}
for r in NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.notificationcenterui"){
 let e=AXUIElementCreateApplication(r.processIdentifier)
 for w in a(e,"AXWindows") as? [AXUIElement] ?? [] {
  print(mode,"window at",pos(w))
  for x in all(w){ let s=a(x,"AXSubrole") as? String ?? ""; if s.hasPrefix("AXNotificationCenter"){
    print("   ",s,(a(x,"AXDescription") as? String ?? "").prefix(70))
    if mode=="close"&&s.hasSuffix("Alert"),let k=acts(x).first(where:{$0.hasPrefix("Name:Close")}){print("   close",AXUIElementPerformAction(x,k as CFString).rawValue)}
    if mode=="allow"&&s.hasSuffix("Alert"){ let n=acts(x); print("   actions",n.map{$0.split(separator:"\n").first ?? ""})
      if let k=n.first(where:{$0.contains("Allow") && !$0.contains("Don")}){print("   allow",AXUIElementPerformAction(x,k as CFString).rawValue)} } } } } }
