import AppKit
import ApplicationServices
let t0=Date()
let app=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.notificationcenterui").first!
var o:AXObserver?
let cb:AXObserverCallback={_,_,n,_ in print(String(format:"%.2f",Date().timeIntervalSince(t0)),n);fflush(stdout)}
print("create",AXObserverCreate(app.processIdentifier,cb,&o).rawValue)
let e=AXUIElementCreateApplication(app.processIdentifier)
for n in ["AXWindowCreated","AXCreated","AXLayoutChanged"]{print(n,AXObserverAddNotification(o!,e,n as CFString,nil).rawValue)}
CFRunLoopAddSource(CFRunLoopGetMain(),AXObserverGetRunLoopSource(o!),.commonModes);fflush(stdout)
RunLoop.main.run(until:Date().addingTimeInterval(45))
