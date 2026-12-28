import AppKit
import ApplicationServices
func a(_ e: AXUIElement,_ n: String)->CFTypeRef?{var v:CFTypeRef?;return AXUIElementCopyAttributeValue(e,n as CFString,&v) == .success ? v:nil}
func s(_ e: AXUIElement,_ n: String)->String{a(e,n) as? String ?? ""}
func all(_ e: AXUIElement,_ d:Int=0)->[AXUIElement]{d>25 ? []:[e]+(a(e,"AXChildren") as? [AXUIElement] ?? []).flatMap{all($0,d+1)}}
let want=CommandLine.arguments[1], limit=Double(CommandLine.arguments[2])!
let app=NSRunningApplication.runningApplications(withBundleIdentifier:"com.Jackson.DynamicNotch.notifications").first!
let t0=Date()
while Date().timeIntervalSince(t0)<limit {
 let els=(a(AXUIElementCreateApplication(app.processIdentifier),"AXWindows") as? [AXUIElement] ?? []).flatMap{all($0)}
 if want=="SHEET" { if els.contains(where:{s($0,"AXRole")=="AXSheet"}){print("sheet after",Int(Date().timeIntervalSince(t0)));exit(0)} }
 else if let b=els.first(where:{s($0,"AXRole")=="AXButton" && [s($0,"AXTitle"),s($0,"AXDescription")].contains(want)}) ?? els.first(where:{s($0,"AXRole")=="AXButton" && all($0).contains{s($0,"AXValue")==want}}) {
  print("press",want,AXUIElementPerformAction(b,"AXPress" as CFString).rawValue,"after",Int(Date().timeIntervalSince(t0)));exit(0)}
 Thread.sleep(forTimeInterval:1)
}
print("NOT FOUND",want)
