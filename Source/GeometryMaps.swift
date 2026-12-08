import AppKit
import ImageIO
import simd

struct Pinhole: Codable {
    let width: Int, height: Int
    let fx: Double, fy: Double, cx: Double, cy: Double
    var valid: Bool { (1...100000).contains(width) && (1...100000).contains(height) && fx > 0 && fy > 0 && [fx,fy,cx,cy].allSatisfy(\.isFinite) }
    func ray(_ x: Int,_ y: Int,_ w: Int,_ h: Int) -> SIMD3<Double> {
        let px = (Double(x)+0.5)*Double(width)/Double(w)-0.5
        let py = (Double(y)+0.5)*Double(height)/Double(h)-0.5
        return SIMD3((px-cx)/fx,(py-cy)/fy,1)
    }
}

struct RigCalibration: Codable {
    let camera: Pinhole, projector: Pinhole
    let cameraToProjectorRotation: [Double], cameraCenterMM: [Double]
    let maxRayGapMM: Double
    var valid: Bool {
        guard camera.valid, projector.valid, maxRayGapMM > 0, maxRayGapMM.isFinite,
              cameraToProjectorRotation.count == 9, cameraCenterMM.count == 3,
              cameraToProjectorRotation.allSatisfy(\.isFinite), cameraCenterMM.allSatisfy(\.isFinite)
        else { return false }
        let x = rotate(SIMD3(1,0,0)), y = rotate(SIMD3(0,1,0)), z = rotate(SIMD3(0,0,1))
        return abs(simd_length(x)-1)<0.001 && abs(simd_length(y)-1)<0.001 &&
            abs(simd_dot(x,y))<0.001 && simd_length(simd_cross(x,y)-z)<0.001 &&
            cameraCenterMM.contains { abs($0)>0.001 }
    }
    func rotate(_ v: SIMD3<Double>) -> SIMD3<Double> {
        let r = cameraToProjectorRotation
        return SIMD3(r[0]*v.x+r[1]*v.y+r[2]*v.z,r[3]*v.x+r[4]*v.y+r[5]*v.z,r[6]*v.x+r[7]*v.y+r[8]*v.z)
    }
}

struct GeometryMaps: Codable {
    let depthPNG: Data, normalPNG: Data
    static func reconstruct(_ rig: RigCalibration, xs: [Int], ys: [Int], valid: [Bool],
                            cameraWidth: Int, cameraHeight: Int, width: Int, height: Int) -> GeometryMaps? {
        guard rig.valid, rig.camera.width*cameraHeight == rig.camera.height*cameraWidth else { return nil }
        let count = width*height
        var depth = [Double](repeating:0,count:count), hits = [Int](repeating:0,count:count)
        let t = rig.cameraCenterMM
        for i in valid.indices where valid[i] {
            let x = xs[i], y = ys[i]
            guard x < width, y < height else { continue }
            let p = rig.projector.ray(x,y,width,height)
            let c = rig.rotate(rig.camera.ray(i%cameraWidth,i/cameraWidth,cameraWidth,cameraHeight))
            let z = ol_depth(p.x,p.y,c.x,c.y,c.z,t[0],t[1],t[2],rig.maxRayGapMM)
            if z >= 1 && z <= 65535 { depth[y*width+x] += z; hits[y*width+x] += 1 }
        }
        guard hits.contains(where: { $0 > 0 }) else { return nil }
        var bytes = [UInt8](repeating:0,count:count*2), normals = [UInt8](repeating:0,count:count*4)
        for i in depth.indices where hits[i]>0 {
            depth[i] /= Double(hits[i])
            let z = UInt16(depth[i].rounded())
            bytes[2*i] = UInt8(z>>8); bytes[2*i+1] = UInt8(truncatingIfNeeded:z)
        }
        func point(_ i: Int) -> SIMD3<Double> { rig.projector.ray(i%width,i/width,width,height)*depth[i] }
        for y in 1..<(height-1) {
            for x in 1..<(width-1) {
                let i = y*width+x
                guard depth[i]>0, [i-1,i+1,i-width,i+width].allSatisfy({
                    depth[$0]>0 && abs(depth[$0]-depth[i]) < max(10,0.05*depth[i])
                }) else { continue }
                let cross = simd_cross(point(i+width)-point(i-width),point(i+1)-point(i-1))
                guard simd_length(cross)>1e-8 else { continue }
                let n = simd_normalize(cross)
                for c in 0..<3 { normals[4*i+c] = UInt8(clamping:Int(((n[c]+1)*127.5).rounded())) }
                normals[4*i+3] = 255
            }
        }
        func png(_ data: [UInt8],_ gray: Bool) -> Data? {
            let info = gray ? CGBitmapInfo.byteOrder16Big : CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue)
            guard let cg = CGImage(width:width,height:height,bitsPerComponent:gray ? 16 : 8,bitsPerPixel:gray ? 16 : 32,
                bytesPerRow:width*(gray ? 2 : 4),space:gray ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB(),
                bitmapInfo:info,provider:CGDataProvider(data:Data(data) as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)
            else { return nil }
            let output = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(destination,cg,nil)
            guard CGImageDestinationFinalize(destination) else { return nil }
            return output as Data
        }
        guard let d = png(bytes,true), let n = png(normals,false) else { return nil }
        return GeometryMaps(depthPNG:d,normalPNG:n)
    }
}
