import simd
import SwiftUI
import MetalKit
import CoreImage

struct OriginalInput: Decodable {
    let name, type: String
    let value, lo, hi: [Double]
}

struct OriginalPreset: Decodable { let name:String; let values:[String:[Double]] }

struct OriginalDefinition: Decodable, Identifiable {
    let id: Int
    let name, credit, description: String
    let presets: [OriginalPreset]
    let inputs: [OriginalInput]
    let images: [String]
    var title: String { name.replacingOccurrences(of:"_",with:" ").capitalized }
    static let directory: URL = {
        let bundled = Bundle.main.resourceURL!.appendingPathComponent("LF1Tools/Originals")
        let library = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Open Lightform/Originals")
        let pointer = library.appendingPathComponent("current.txt")
        guard let version = try? String(contentsOf: pointer, encoding: .utf8),
              UUID(uuidString: version) != nil else { return bundled }
        let folder = library.appendingPathComponent(version, isDirectory: true)
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("catalog.json")),
              let catalog = try? JSONDecoder().decode([OriginalDefinition].self, from: data),
              catalog.count == 77,
              catalog.allSatisfy({ FileManager.default.fileExists(atPath: folder.appendingPathComponent($0.name + ".msl").path) })
        else { return bundled }
        return folder
    }()
    static let all: [OriginalDefinition] = {
        guard let data = try? Data(contentsOf:directory.appendingPathComponent("catalog.json")) else { return [] }
        return (try? JSONDecoder().decode([OriginalDefinition].self,from:data)) ?? []
    }()
}

struct OriginalControls: View {
    let definition: OriginalDefinition
    @Binding var settings: [String:[Double]]?
    private func binding(_ input: OriginalInput,_ component: Int) -> Binding<Double> {
        Binding(get:{ settings?[input.name]?[safe:component] ?? input.value[component] },set:{ v in
            var all = settings ?? [:]
            var vector = all[input.name] ?? input.value
            if vector.count != input.value.count { vector = input.value }
            vector[component] = v
            all[input.name] = vector
            settings = all
        })
    }
    var body: some View {
        if !definition.presets.isEmpty {
            Menu(L10n.text("Creator-Preset laden")) {
                ForEach(definition.presets.indices,id: \.self) { i in
                    Button(definition.presets[i].name) { settings = definition.presets[i].values }
                }
            }
        }
        ForEach(definition.inputs.indices,id:\.self) { index in
            let input = definition.inputs[index]
            if input.type == "bool" {
                let field = binding(input,0)
                Toggle(input.name,isOn:Binding(get:{ field.wrappedValue != 0 },set:{ field.wrappedValue = $0 ? 1 : 0 }))
            } else {
                ForEach(input.value.indices,id:\.self) { c in
                    let low = input.lo[safe:c] ?? input.lo[0]
                    let high = input.hi[safe:c] ?? input.hi[0]
                    let field = binding(input,c)
                    if high > low {
                        HStack {
                            Text(input.name + (input.value.count > 1 ? " " + (input.type == "color" ? ["R","G","B","A"][c] : ["X","Y","Z"][c]) : ""))
                            Spacer()
                            Text(field.wrappedValue.formatted(.number.precision(.fractionLength(0...2))))
                        }.font(.caption)
                        if input.type == "long" { Slider(value:field,in:low...high,step:1) }
                        else { Slider(value:field,in:low...high) }
                    }
                }
            }
        }
        Button(L10n.text("Originalwerte wiederherstellen")) { settings = nil }
    }
}

private extension Array {
    subscript(safe i:Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

final class OriginalRenderer {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let target: MTLTexture
    let sampler: MTLSamplerState
    let context: CIContext
    let start = ProcessInfo.processInfo.systemUptime
    private var pipelines: [Int:MTLComputePipelineState] = [:]
    private var failed: [Int:String] = [:]
    private var maps: [String:MTLTexture] = [:]
    private weak var lastRGB: NSImage?
    private weak var lastDisp: NSImage?
    private weak var lastNormals: NSImage?
    init?() {
        guard let d = MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue() else { return nil }
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:640,height:360,mipmapped:false)
        desc.usage=[.shaderRead,.shaderWrite]
        let sd=MTLSamplerDescriptor()
        sd.minFilter = .linear; sd.magFilter = .linear
        sd.sAddressMode = .repeat; sd.tAddressMode = .repeat
        guard let tex=d.makeTexture(descriptor:desc),let sm=d.makeSamplerState(descriptor:sd) else { return nil }
        device=d; queue=q; target=tex; sampler=sm; context=CIContext(mtlDevice:d)
    }

    private func pipeline(_ def: OriginalDefinition) throws -> MTLComputePipelineState {
        if let p=pipelines[def.id] { return p }
        if let msg=failed[def.id] { throw LF1Tools.error(msg) }
        do {
            let url=OriginalDefinition.directory.appendingPathComponent(def.name+".msl")
            guard FileManager.default.fileExists(atPath:url.path) else {
                throw LF1Tools.error(L10n.text("Creator-Effekte importieren.command erneut ausführen und die App neu öffnen."))
            }
            let code=try String(contentsOf:url,encoding:.utf8)
            let lib=try device.makeLibrary(source:code,options:nil)
            guard let kernel=lib.makeFunction(name:"lfKernel") else { throw LF1Tools.error(L10n.format("Metal-Kernel fehlt: %@", def.title)) }
            let p=try device.makeComputePipelineState(function:kernel)
            pipelines[def.id]=p
            return p
        } catch { failed[def.id]=error.localizedDescription; throw error }
    }

    private func texture(_ source:String,rgb:NSImage?,disp:NSImage?,normals:NSImage?) throws -> MTLTexture {
        if let tex=maps[source] {return tex}
        let cg:CGImage
        if !source.hasPrefix("lightform:") {
            let url=OriginalDefinition.directory.appendingPathComponent(source)
            guard let im=NSImage(contentsOf:url)?.cgImage(forProposedRect:nil,context:nil,hints:nil)
            else { throw LF1Tools.error(L10n.format("Effekttextur fehlt: %@", source)) }
            cg=im
        } else {
            let input = source == "lightform:scan_disparity" || (source == "lightform:scan_normals" && normals == nil) ? disp :
                (source == "lightform:scan_normals" ? normals : rgb)
            guard let im=input?.cgImage(forProposedRect:nil,context:nil,hints:nil)
            else { throw LF1Tools.error(L10n.format("Für diesen Effekt die passende Scanquelle laden: %@", source)) }
            switch source {
            case "lightform:scan_edge_distance","lightform:scan_edge_trace","lightform:scan_edge_distance_trace":
                cg=try EdgeField.make(im,trace:source != "lightform:scan_edge_distance")
            case "lightform:scan_rgb_cartoonized":
                let poster=CIImage(cgImage:im).applyingFilter("CIColorPosterize",parameters:["inputLevels":6])
                guard let result=context.createCGImage(poster,from:poster.extent) else { throw LF1Tools.error(L10n.text("Farbkarte fehlgeschlagen")) }
                cg=result
            case "lightform:scan_normals" where normals == nil:
                cg=try EdgeField.normalMap(im)
            default: cg=im
            }
        }
        let tex=try MTKTextureLoader(device:device).newTexture(cgImage:cg,options:[.SRGB:false,.origin:MTKTextureLoader.Origin.flippedVertically])
        maps[source]=tex
        return tex
    }

    func frame(_ def:OriginalDefinition,settings:[String:[Double]],speed:Double,duration:Double,level:Double,
               rgb:NSImage?,disp:NSImage?,normals:NSImage?) throws -> NSImage {
        if rgb !== lastRGB || disp !== lastDisp || normals !== lastNormals {
            maps.removeAll();lastRGB=rgb;lastDisp=disp;lastNormals=normals
        }
        let pipe=try pipeline(def)
        let images=try def.images.map { try texture($0,rgb:rgb,disp:disp,normals:normals) }
        var slots=[SIMD4<Float>](repeating:.zero,count:def.inputs.count+2)
        slots[0]=SIMD4(Float((ProcessInfo.processInfo.systemUptime-start)*speed),Float(max(duration,1)),Float(level),0)
        let date=Date(), cal=Calendar(identifier:.gregorian)
        slots[1]=SIMD4(Float(cal.component(.year,from:date)),Float(cal.component(.month,from:date)),Float(cal.component(.day,from:date)),Float(date.timeIntervalSince(cal.startOfDay(for:date))))
        for (i,field) in def.inputs.enumerated() {
            for (j,initial) in field.value.enumerated() {
                let v=settings[field.name]?[safe:j] ?? initial
                slots[i+2][j] = ["bool","long"].contains(field.type) ? Float(bitPattern:UInt32(bitPattern:Int32(clamping:Int(v.rounded())))) : Float(v)
            }
        }
        guard let cmd=queue.makeCommandBuffer(),let enc=cmd.makeComputeCommandEncoder() else { throw LF1Tools.error(L10n.text("Metal-Encoder fehlt")) }
        enc.setComputePipelineState(pipe)
        slots.withUnsafeBytes { enc.setBytes($0.baseAddress!,length:$0.count,index:0) }
        enc.setTexture(target,index:1)
        for (i,tex) in images.enumerated() {enc.setTexture(tex,index:i+2);enc.setSamplerState(sampler,index:i+2)}
        enc.dispatchThreadgroups(MTLSize(width:80,height:45,depth:1),threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
        enc.endEncoding();cmd.commit();cmd.waitUntilCompleted()
        guard cmd.status == .completed,let ci=CIImage(mtlTexture:target,options:nil),
              let cg=context.createCGImage(ci,from:ci.extent) else {throw LF1Tools.error(L10n.text("Originaleffekt konnte nicht gerendert werden."))}
        return NSImage(cgImage:cg,size:ci.extent.size)
    }
}

// Lightform-specific intermediate maps are reconstructed from the available scan images.
private enum EdgeField {
    static let w=640,h=360
    static func gray(_ image:CGImage) throws -> [UInt8] {
        var values=[UInt8](repeating:0,count:w*h)
        try values.withUnsafeMutableBytes { bytes in
            guard let c=CGContext(data:bytes.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w,
                space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue)
            else {throw LF1Tools.error(L10n.text("Scanmap konnte nicht gelesen werden"))}
            c.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        }
        return values
    }
    static func bitmap(_ values:[UInt8]) throws -> CGImage {
        guard let image=CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,
             space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
             provider:CGDataProvider(data:Data(values) as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
        else {throw LF1Tools.error(L10n.text("Scanmap konnte nicht aufgebaut werden"))}
        return image
    }
    static func normalMap(_ image:CGImage) throws -> CGImage {
        let g=try gray(image)
        var rgba=[UInt8](repeating:255,count:w*h*4)
        for y in 0..<h {for x in 0..<w {
            let i=y*w+x
            let dx=Float(g[y*w+min(w-1,x+1)])-Float(g[y*w+max(0,x-1)])
            let dy=Float(g[min(h-1,y+1)*w+x])-Float(g[max(0,y-1)*w+x])
            let n=simd_normalize(SIMD3<Float>(-dx,dy,12))
            for c in 0..<3 {rgba[4*i+c]=UInt8(clamping:Int((n[c]+1)*127.5))}
        }}
        return try bitmap(rgba)
    }
    static func make(_ image:CGImage,trace:Bool) throws -> CGImage {
        let g=try gray(image)
        var dist=[Int](repeating:256,count:w*h), phase=[UInt8](repeating:0,count:w*h), queue=[Int]()
        for y in 1..<(h-1) {for x in 1..<(w-1) {
            let i=y*w+x
            let dx=abs(Int(g[i+1])-Int(g[i-1])),dy=abs(Int(g[i+w])-Int(g[i-w]))
            if dx+dy>32 {dist[i]=0;queue.append(i)}
        }}
        // Assign a traversal coordinate within each connected edge component.
        for seed in queue where phase[seed]==0 {
            var part=[seed],pos=0
            phase[seed]=1
            while pos<part.count {
                let i=part[pos];pos+=1
                for j in [i-1,i+1,i-w,i+w,i-w-1,i-w+1,i+w-1,i+w+1] where dist[j]==0 && phase[j]==0 {
                    phase[j]=1;part.append(j)
                }
            }
            for (j,i) in part.enumerated() {phase[i]=UInt8(1+j*254/max(1,part.count-1))}
        }
        var head=0
        while head<queue.count {
            let i=queue[head];head+=1
            for j in [i%w==0 ? -1:i-1,i%w==w-1 ? -1:i+1,i-w,i+w] where dist.indices.contains(j) && dist[j]>dist[i]+1 {
                dist[j]=dist[i]+1;phase[j]=phase[i];queue.append(j)
            }
        }
        var rgba=[UInt8](repeating:255,count:w*h*4)
        for i in dist.indices {
            let d=UInt8(clamping:dist[i]*2)
            rgba[4*i]=trace ? phase[i]:d;rgba[4*i+1]=d;rgba[4*i+2]=d
        }
        return try bitmap(rgba)
    }
}
