import UIKit

struct PhotoConverter {
    static func convert(_ image: UIImage, title: String, colorCount: Int, detail: Int) async -> Puzzle? {
        guard let cg = image.cgImage else { return nil }
        let aspect = Double(cg.width) / Double(cg.height)
        let width = cg.width >= cg.height ? detail : max(1, Int(Double(detail) * aspect))
        let height = cg.height > cg.width ? detail : max(1, Int(Double(detail) / aspect))
        let bytesPerPixel = 4, bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        let didDraw = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard didDraw else { return nil }
        let k=max(4,min(32,colorCount)); var samples:[(Double,Double,Double)]=[]
        for i in stride(from:0,to:width*height,by:max(1,(width*height)/5000)) { let p=i*4; samples.append((Double(pixels[p]),Double(pixels[p+1]),Double(pixels[p+2]))) }
        var centers=(0..<k).map { samples[$0*samples.count/k] }
        for _ in 0..<6 {
            var sums=Array(repeating:(0.0,0.0,0.0,0),count:k)
            for c in samples { let nearest=centers.indices.min{dist(c,centers[$0])<dist(c,centers[$1])}!; sums[nearest].0 += c.0; sums[nearest].1 += c.1; sums[nearest].2 += c.2; sums[nearest].3 += 1 }
            centers=centers.indices.map { i in let s=sums[i]; return s.3 == 0 ? centers[i] : (s.0/Double(s.3),s.1/Double(s.3),s.2/Double(s.3)) }
        }
        var labels=[Int](repeating:0,count:width*height)
        for i in labels.indices {let p=i*4; let c=(Double(pixels[p]),Double(pixels[p+1]),Double(pixels[p+2])); labels[i]=centers.indices.min{dist(c,centers[$0])<dist(c,centers[$1])}!}
        // Merge tiny isolated color specks into their most common neighboring region.
        for _ in 0..<2 { var next=labels; for y in 1..<height-1 {for x in 1..<width-1 {let i=y*width+x; let neighbors=[labels[i-1],labels[i+1],labels[i-width],labels[i+width]]; if neighbors.filter({$0==labels[i]}).count == 0 {next[i]=neighbors.max(by:{a,b in neighbors.filter{$0==a}.count < neighbors.filter{$0==b}.count})!}}}; labels=next }
        // Connected-component IDs make every contiguous color island independently tappable.
        var regions=[Int](repeating:-1,count:labels.count), regionColor=[Int](), rid=0
        for start in labels.indices where regions[start] < 0 { let color=labels[start]; var queue=[start], head=0; regions[start]=rid
            while head<queue.count {let i=queue[head];head+=1; let x=i%width,y=i/width
                for j in [x>0 ? i-1 : -1,x+1<width ? i+1 : -1,y>0 ? i-width : -1,y+1<height ? i+width : -1] where j>=0 && regions[j] < 0 && labels[j] == color {regions[j]=rid;queue.append(j)} }
            regionColor.append(color);rid+=1
        }
        let cells=labels.indices.map{Cell(x:$0%width,y:$0/width,region:regions[$0],color:labels[$0])}
        let palette = centers.enumerated().map { entry -> PaletteColor in
            let r = UInt32(max(0, min(255, Int(entry.element.0))))
            let g = UInt32(max(0, min(255, Int(entry.element.1))))
            let b = UInt32(max(0, min(255, Int(entry.element.2))))
            return PaletteColor(id: entry.offset, hex: (r << 16) | (g << 8) | b)
        }
        return Puzzle(id:UUID().uuidString,title:title,category:"My Creations",width:width,height:height,cells:cells,palette:palette)
    }
    private static func dist(_ a:(Double,Double,Double),_ b:(Double,Double,Double))->Double { let dr=a.0-b.0,dg=a.1-b.1,db=a.2-b.2; return 0.2126*dr*dr+0.7152*dg*dg+0.0722*db*db }
}
