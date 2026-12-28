import CoreGraphics
import Foundation
let a=CommandLine.arguments, p=CGPoint(x:Double(a[2])!,y:Double(a[3])!)
func ev(_ t:CGEventType,_ b:CGMouseButton = .left){CGEvent(mouseEventSource:nil,mouseType:t,mouseCursorPosition:p,mouseButton:b)!.post(tap:.cghidEventTap);usleep(60000)}
ev(.mouseMoved); ev(.mouseMoved); usleep(200000)
if a[1]=="click" {ev(.leftMouseDown);ev(.leftMouseUp)}
if a[1]=="right" {ev(.rightMouseDown,.right);ev(.rightMouseUp,.right)}
print(a[1],p)
