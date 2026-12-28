import AppKit
import UserNotifications
class D:NSObject,NSApplicationDelegate,UNUserNotificationCenterDelegate{
 func applicationDidFinishLaunching(_ n:Notification){
  let c=UNUserNotificationCenter.current(); c.delegate=self
  c.requestAuthorization(options:[.alert,.sound]){ok,e in
   NSLog("auth \(ok) \(String(describing:e))")
   let m=UNMutableNotificationContent(); m.title=CommandLine.arguments.dropFirst().first ?? "T"; m.body="Hello from the tester"
   c.add(UNNotificationRequest(identifier:UUID().uuidString,content:m,trigger:nil)){NSLog("add \(String(describing:$0))")}
   DispatchQueue.main.asyncAfter(deadline:.now()+6){NSApp.terminate(nil)} } }
 func userNotificationCenter(_ c:UNUserNotificationCenter,willPresent n:UNNotification) async->UNNotificationPresentationOptions{[.banner,.list]}
}
let d=D();NSApplication.shared.delegate=d;NSApp.setActivationPolicy(.accessory);NSApp.run()
