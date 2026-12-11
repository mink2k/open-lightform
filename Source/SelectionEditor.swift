import SwiftUI
import AppKit

struct SelectionEditor: View {
    let reference: NSImage?
    var disparity: NSImage? = nil
    var distance: NSImage? = nil
    @State private var referenceChoice = 0
    private var selectedReference: NSImage? {
        switch referenceChoice {
        case 1: return disparity
        case 2: return distance
        default: return reference
        }
    }
    var initialMask: Data? = nil
    let commit: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var tool = "Zauberstab"
    @State private var subtract = false
    @State private var radius = 12.0
    @State private var tolerance = 35.0
    @State private var mask = [UInt8](repeating: 0, count: 1920*1080)
    @State private var source: [UInt8] = []
    @State private var zoom: CGFloat = 1
    @State private var nodes: [CGPoint] = []
    @State private var previous: CGPoint?
    @State private var undo: [[UInt8]] = []
    static let w = 1920, h = 1080
    private let bounds = CGRect(x: 0, y: 0, width: 1920, height: 1080)

    var body: some View {
        VStack(alignment: .leading) {
            if disparity != nil {
                Picker(L10n.text("Auswahlquelle"),selection:$referenceChoice) {
                    Text(L10n.text("Projektorbild")).tag(0)
                    Text(L10n.text("Disparität")).tag(1)
                    Text(L10n.text("Maskendistanz")).tag(2)
                }.onChange(of:referenceChoice) { _,_ in readReference() }
            }
            Picker(L10n.text("Werkzeug"), selection: $tool) {
                ForEach(["Zauberstab","Zauberpinsel","Pinsel","Lasso","Polygon","Rechteck","Ellipse"], id: \.self) { Text(L10n.text($0)).tag($0) }
            }.pickerStyle(.segmented).onChange(of: tool) { _, _ in nodes = []; previous = nil }
            HStack {
                Toggle(L10n.text("Abziehen"), isOn: $subtract)
                Text(L10n.text("Radius")); Slider(value: $radius, in: (1.0/3.0)...60)
                Text(L10n.text("Farbtoleranz")); Slider(value: $tolerance, in: 0...180)
            }
            HStack {
                Label(L10n.text("Zoom"),systemImage:"magnifyingglass")
                Slider(value:$zoom,in:1...8,step:0.25).frame(width:180)
                Text("\(Int(zoom*100)) %").monospacedDigit()
                Button(L10n.text("Einpassen")) { zoom = 1 }
            }
            ScrollView([.horizontal,.vertical]) {
            ZStack(alignment: .topLeading) {
                Color.black
                if let reference = selectedReference { Image(nsImage: reference).resizable().aspectRatio(contentMode: .fit).frame(width:640,height:360) }
                if let overlay = raster() {
                    Color.cyan.opacity(0.50).mask {
                        Image(decorative:overlay,scale:1).resizable().interpolation(.none).luminanceToAlpha()
                    }
                }
                Path { path in
                    guard let first = nodes.first else { return }
                    if ["Rechteck","Ellipse"].contains(tool), let last = nodes.last {
                        let box = boxFor(first,last)
                        if tool == "Ellipse" { path.addEllipse(in: box) } else { path.addRect(box) }
                    } else {
                        path.move(to: first)
                        for p in nodes.dropFirst() { path.addLine(to: p) }
                    }
                }.stroke(.yellow,lineWidth: 2)
            }.frame(width:640,height:360).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { change in
                    let p = point(change.location)
                    if previous == nil && tool != "Polygon" { checkpoint() }
                    switch tool {
                    case "Pinsel","Zauberpinsel": paint(from: previous ?? p, to: p)
                    case "Lasso": nodes.append(p)
                    case "Rechteck","Ellipse": nodes = [point(change.startLocation),p]
                    default: break
                    }
                    previous = p
                }.onEnded { change in
                    let p = point(change.location)
                    switch tool {
                    case "Polygon": nodes.append(p)
                    case "Zauberstab": flood(p)
                    case "Rechteck","Ellipse","Lasso": finishShape()
                    default: break
                    }
                    previous = nil
                })
                .scaleEffect(zoom,anchor:.topLeading)
                .frame(width:640*zoom,height:360*zoom,alignment:.topLeading)
            }.frame(width:640,height:360)
            HStack {
                Button(L10n.text("Rückgängig")) {
                    if tool == "Polygon", !nodes.isEmpty { nodes.removeLast() }
                    else if let last = undo.popLast() { mask = last }
                }.disabled(nodes.isEmpty && undo.isEmpty)
                if tool == "Polygon" {
                    Button(L10n.text("Polygon schließen")) { checkpoint(); finishShape() }.disabled(nodes.count < 3)
                }
                Spacer()
                Button(L10n.text("Abbrechen")) { dismiss() }
                Button(initialMask == nil ? L10n.text("Fläche anlegen") : L10n.text("Maske übernehmen")) {
                    guard let cg = raster(),
                          let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { return }
                    commit(png); dismiss()
                }.disabled(!mask.contains(255) || !nodes.isEmpty)
            }
        }.padding().onAppear { readReference(); readMask() }
    }
    private func point(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(639.999,max(0,p.x)), y: min(359.999,max(0,p.y)))
    }
    private func boxFor(_ a: CGPoint,_ b: CGPoint) -> CGRect {
        CGRect(x:min(a.x,b.x),y:min(a.y,b.y),width:abs(a.x-b.x),height:abs(a.y-b.y))
    }
    private func checkpoint() {
        undo.append(mask)
        if undo.count > 12 { undo.removeFirst() }
    }
    private func finishShape() {
        defer { nodes.removeAll() }
        guard let first = nodes.first, let last = nodes.last else { return }
        let path = CGMutablePath()
        switch tool {
        case "Ellipse": path.addEllipse(in: boxFor(first,last))
        case "Rechteck": path.addRect(boxFor(first,last))
        default:
            guard nodes.count >= 3 else { return }
            path.addLines(between: nodes); path.closeSubpath()
        }
        var result = mask
        let box = path.boundingBoxOfPath.intersection(CGRect(x:0,y:0,width:640,height:360))
        guard !box.isNull else { return }
        let add: UInt8 = subtract ? 0 : 255
        for y in Int(box.minY*3)..<min(Self.h,Int(ceil(box.maxY*3))) {
            for x in Int(box.minX*3)..<min(Self.w,Int(ceil(box.maxX*3))) where path.contains(CGPoint(x: (CGFloat(x)+0.5)/3,y: (CGFloat(y)+0.5)/3)) {
                result[y*Self.w+x] = add
            }
        }
        mask = result
    }
    private func paint(from a: CGPoint,to b: CGPoint) {
        var result = mask
        let steps = max(1,Int(ceil(hypot(b.x-a.x,b.y-a.y)/max(1,radius/2))))
        for step in 0...steps {
            let t = CGFloat(step)/CGFloat(steps)
            let p = CGPoint(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t)
            let seed = Int(p.y*3)*Self.w+Int(p.x*3)
            for y in max(0,Int((p.y-radius)*3))...min(Self.h-1,Int((p.y+radius)*3)) {
                for x in max(0,Int((p.x-radius)*3))...min(Self.w-1,Int((p.x+radius)*3)) {
                    let i = y*Self.w+x
                    if hypot(CGFloat(x)/3-p.x,CGFloat(y)/3-p.y) <= radius &&
                        (tool != "Zauberpinsel" || similar(i,seed)) { result[i] = subtract ? 0 : 255 }
                }
            }
        }
        mask = result
    }
    private func similar(_ i: Int,_ seed: Int) -> Bool {
        guard source.count == Self.w*Self.h*4, source[4*i+3] > 0, source[4*seed+3] > 0 else { return false }
        return (0..<3).allSatisfy { abs(Int(source[4*i+$0])-Int(source[4*seed+$0])) <= Int(tolerance) }
    }
    private func flood(_ p: CGPoint) {
        let seed = Int(p.y*3)*Self.w+Int(p.x*3)
        let pixels = source, width = Self.w, height = Self.h
        guard pixels.count == width*height*4, pixels[seed*4+3] > 0 else { return }
        let cutoff = Int(tolerance), value: UInt8 = subtract ? 0 : 255
        let red=Int(pixels[seed*4]), green=Int(pixels[seed*4+1]), blue=Int(pixels[seed*4+2])
        var result = mask, visited = [Bool](repeating:false,count:mask.count), queue = [seed]
        visited[seed] = true
        func visit(_ i:Int) {
            guard !visited[i] else { return }
            visited[i] = true
            let j=i*4
            if pixels[j+3]>0 && abs(Int(pixels[j])-red)<=cutoff &&
                abs(Int(pixels[j+1])-green)<=cutoff && abs(Int(pixels[j+2])-blue)<=cutoff { queue.append(i) }
        }
        var head = 0
        while head < queue.count {
            let i = queue[head]; head += 1
            result[i] = value
            let x = i % width
            if x>0 {visit(i-1)}
            if x+1<width {visit(i+1)}
            if i>=width {visit(i-width)}
            if i+width<width*height {visit(i+width)}
        }
        mask = result
    }
    private func readMask() {
        guard let initialMask, let bitmap = NSBitmapImageRep(data: initialMask), let cg = bitmap.cgImage else { return }
        var values = [UInt8](repeating: 0, count: Self.w * Self.h)
        values.withUnsafeMutableBytes { ptr in
            let context = CGContext(data: ptr.baseAddress, width: Self.w, height: Self.h, bitsPerComponent: 8,
                bytesPerRow: Self.w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            context?.draw(cg, in: bounds)
        }
        mask = values.map { $0 > 127 ? 255 : 0 }
    }
    private func readReference() {
        guard let reference = selectedReference, let cg = reference.cgImage(forProposedRect:nil,context:nil,hints:nil) else { return }
        var rgba = [UInt8](repeating:0,count:Self.w*Self.h*4)
        rgba.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(data:ptr.baseAddress,width:Self.w,height:Self.h,bitsPerComponent:8,
                bytesPerRow:Self.w*4,space:CGColorSpaceCreateDeviceRGB(),
                bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            let scale = min(bounds.width/CGFloat(cg.width),bounds.height/CGFloat(cg.height))
            let w = CGFloat(cg.width)*scale, h = CGFloat(cg.height)*scale
            ctx.draw(cg,in:CGRect(x:(bounds.width-w)/2,y:(bounds.height-h)/2,width:w,height:h))
        }
        source = rgba
    }
    private func raster() -> CGImage? {
        CGImage(width:Self.w,height:Self.h,bitsPerComponent:8,bitsPerPixel:8,
                bytesPerRow:Self.w,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:[],
                provider:CGDataProvider(data:Data(mask) as CFData)!,decode:nil,
                shouldInterpolate:false,intent:.defaultIntent)
    }
}
