// Run via Tests/check-macos.sh with the compiled app's default.metallib.
import Foundation
import Metal

enum CheckError: Error { case unavailable(String), failed(String) }
func verify() throws {
    guard CommandLine.arguments.count == 2, let gpu = MTLCreateSystemDefaultDevice(),
          let queue = gpu.makeCommandQueue() else { throw CheckError.unavailable("Metal-Gerät oder Bibliothek fehlt.") }
    let library = try gpu.makeLibrary(URL: URL(fileURLWithPath: CommandLine.arguments[1]))
    guard let fn = library.makeFunction(name: "surfaceEffect") else { throw CheckError.failed("surfaceEffect fehlt.") }
    let pipeline = try gpu.makeComputePipelineState(function: fn)
    let n = 32
    let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: n, height: n, mipmapped: false)
    desc.storageMode = .shared
    desc.usage = [.shaderRead, .shaderWrite]
    guard let dst = gpu.makeTexture(descriptor: desc), let src = gpu.makeTexture(descriptor: desc) else {
        throw CheckError.failed("Testtexturen fehlen.")
    }
    let region = MTLRegionMake2D(0,0,n,n)
    var input = [UInt8](repeating:255,count:n*n*4)
    for y in 0..<n {
        for x in 0..<n {
            let i = (y*n+x)*4
            input[i] = UInt8((x*23+y*7)%256)
            input[i+1] = UInt8((x*5+y*21)%256)
            input[i+2] = UInt8((x*13+y*9)%256)
        }
    }
    input.withUnsafeBytes { src.replace(region: region, mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: n*4) }
    func frame(_ effect: Int,_ strength: Float) throws -> [UInt8] {
        guard let cmd = queue.makeCommandBuffer(), let enc = cmd.makeComputeCommandEncoder() else {
            throw CheckError.failed("Kein Encoder.")
        }
        var params = SIMD4<Float>(0.37, Float(effect), 1, strength)
        enc.setComputePipelineState(pipeline)
        enc.setTexture(dst,index:0)
        enc.setTexture(src,index:1)
        enc.setBytes(&params,length:MemoryLayout.size(ofValue:params),index:0)
        enc.dispatchThreadgroups(MTLSize(width:n/8,height:n/8,depth:1), threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
        enc.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        guard cmd.status == .completed else { throw CheckError.failed(cmd.error?.localizedDescription ?? "GPU-Fehler") }
        var bytes = [UInt8](repeating:0,count:input.count)
        bytes.withUnsafeMutableBytes { dst.getBytes($0.baseAddress!, bytesPerRow:n*4,from:region,mipmapLevel:0) }
        return bytes
    }
    for effect in 0..<116 {
        let silent = try frame(effect,0)
        let active = try frame(effect,1)
        guard silent != active else { throw CheckError.failed("Effekt " + String(effect) + " reagiert nicht auf den Pegel.") }
    }
    print("116 Effekte mit und ohne Audio-Modulation auf " + gpu.name + " geprüft.")
}
try verify()
