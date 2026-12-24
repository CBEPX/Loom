import Foundation
import Loom3D
import LoomCompiler
import LoomCore

@inline(never) func measured(_ stage: EngineStage, _ frames: Int) { for _ in 0..<frames { stage.step(1 / 60) } }
@inline(never) func measuredSync(_ stage: EngineStage, _ name: String, _ frames: Int) throws {
    for i in 0..<frames { try stage.set(name, .int(i)); stage.step(1 / 60) }
}
let args = CommandLine.arguments
let stage = try EngineStage(LoomCompiler.compile(String(contentsOfFile: args[1], encoding: .utf8)))
for pair in args[3].split(separator: ",") {
    let p = pair.split(separator: "=").map(String.init)
    try stage.set(p[0], Int(p[1]).map(Value.int) ?? .string(p[1]))
}
stage.settle()
for _ in 0..<30 { stage.step(1 / 60) }
let frames = Int(args[2])!
if args.count > 4 { try measuredSync(stage, args[4], frames) } else { measured(stage, frames) }
print("SCENEHASH", args[1], stage.nodeCount, String(stage.digest, radix: 16))
