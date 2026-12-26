import AppKit
let names = ["stereo", "scope", "terrain", "trace", "prism", "grain"]
precondition(names.allSatisfy { StyleCatalog.isNew($0) && StyleCatalog.paletteList($0).count == 3 })
precondition(Set(names.flatMap { StyleCatalog.paletteList($0).map { $0.1 } }).count == 18)
let fx = ExtendedStyleFX()
var m = Metrics(); m.level = 0.1; m.leftRMS = 0.20; m.rightRMS = 0.05; m.stereoAvailable = true; m.bands = [Float](repeating: 0.65, count: 32); m.scopeMin = [Float](repeating:-0.1,count:128); m.scopeMax = [Float](repeating:0.1,count:128); m.scopeHighFirst = [Bool](repeating:false,count:128)
fx.activate("stereo")
for _ in 0..<60 { fx.update(dt:1.0/60,metrics:m,fresh:true,level:0.5,kick:0.4) }
precondition(fx.left > fx.right * 2, "Stereo channel independence was lost")
fx.activate("trace")
for _ in 0..<60 { fx.update(dt:1.0/60,metrics:m,fresh:true,level:0.5,kick:0.4) }
precondition((0..<fx.historyCount).contains { fx.historyAt(row:0,column:$0) > 0.1 }, "Trace did not record incoming data")
for _ in 0..<360 { fx.update(dt:1.0/60,metrics:m,fresh:false,level:0,kick:0) }
precondition((0..<fx.historyCount).allSatisfy { fx.historyAt(row:0,column:$0) < 0.001 }, "Old history must fade out after silence")
fx.activate("scope"); fx.update(dt:0.02,metrics:m,fresh:true,level:0.5,kick:0.4)
precondition(fx.scopeMin.count == 128 && fx.scopeMax.count == 128)
fx.update(dt:0.02,metrics:m,fresh:false,level:0,kick:0)
precondition(fx.scopeMin.isEmpty && fx.scopeMax.isEmpty, "Scope must drop stale input")
print("Six modes, palettes, stereo independence and history decay passed")
