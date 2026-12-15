import Foundation
@main struct Check {
 static func main(){
 var edge=InputEdges()
 precondition(edge.read([.ok],0) == .ok)
 precondition(edge.read([.ok],1) == nil)
 precondition(edge.read([],2) == nil)
 precondition(edge.read([.down],3) == .down)
 precondition(edge.read([.down],3.2) == nil)
 precondition(edge.read([.down],3.5) == .down)
 precondition(edge.read([.ok,.back],4) == nil)
 precondition(edge.read([.ok],4.7) == nil)
 print("8 input checks passed")
 }
}
