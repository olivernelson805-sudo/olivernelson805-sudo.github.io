import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers

struct HomeView: View {
    @State private var store = PuzzleStore.shared
    @State private var selected: Puzzle?
    @State private var photo: PhotosPickerItem?
    @State private var isImporting = false
    @State private var showCamera = false
    @State private var colorCount = 24
    @State private var detailLevel = 56
    @State private var photoImportError: String?
    @State private var section = "Discover"
    private let columns=[GridItem(.adaptive(minimum:210),spacing:18)]
    var body: some View {
        NavigationStack {
            ZStack { Color(red:0.965,green:0.957,blue:0.925).ignoresSafeArea(); PixelGridBackdrop().ignoresSafeArea()
                ScrollView {
                    VStack(alignment:.leading,spacing:25) {
                        header
                        HStack(spacing:15) {
                            Button { if let p=store.puzzles.first(where:{$0.progress>0 && $0.progress<1}) ?? store.puzzles.first { selected=p } } label: { promo("Continue coloring", subtitle:"Your happy place is waiting", icon:"paintpalette.fill", tint:Color(red:0.65,green:0.16,blue:0.15)) }
                            PhotosPicker(selection:$photo,matching:.images) { promo("Create from photo",subtitle:"Make your own puzzle",icon:"camera.fill",tint:Color(red:0.16,green:0.38,blue:0.28)) }
                        }
                        HStack { VStack(alignment:.leading,spacing:4){Text("A little color, a lot of calm.").font(.system(size:28,weight:.bold,design:.monospaced)).foregroundStyle(.black); Text("Pick a picture and make it yours.").foregroundStyle(Color(red:0.24,green:0.25,blue:0.28))}; Spacer(); Image(systemName:"sparkles").font(.system(size:30)).foregroundStyle(.orange) }
                        HStack(spacing:9) { ForEach(["Discover", "My Creations", "Completed"], id: \.self) { item in Button(item) { section = item }.font(.system(size:14,weight:.semibold,design:.rounded)).padding(.horizontal,15).padding(.vertical,9).background(section == item ? Color(red:0.62,green:0.08,blue:0.13) : Color.black, in: RoundedRectangle(cornerRadius:4)).foregroundStyle(.white) } }
                        if section == "Discover" {
                            CommunityGalleryView(colorCount: colorCount, detailLevel: detailLevel) { puzzle in
                                selected = puzzle
                            }
                        } else {
                            LazyVGrid(columns:columns,spacing:18) {
                                ForEach(filtered) { puzzle in Button { selected=puzzle } label: { ArtworkCard(puzzle:puzzle) }.buttonStyle(.plain).contextMenu { Button("Rename",systemImage:"pencil"){rename(puzzle)}; Button("Duplicate",systemImage:"plus.square.on.square"){var copy=puzzle;copy.id=UUID().uuidString;copy.title += " Copy";copy.completed=[];store.update(copy)}; if puzzle.id.hasPrefix("photo-") || puzzle.category == "My Creations" { Button("Delete",systemImage:"trash",role:.destructive){store.delete(puzzle.id)} } } }
                            }
                        }
                    }.padding(.horizontal,26).padding(.top,18).padding(.bottom,36)
                }
            }
            .navigationDestination(item:$selected) { puzzle in GameView(puzzleID:puzzle.id) }
            .sheet(isPresented: $showCamera) { CameraPicker { image in Task { await convert(image) } }.ignoresSafeArea() }
            .fileImporter(isPresented:$isImporting,allowedContentTypes:[.image]) { result in if case .success(let url) = result { let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }; if let data = try? Data(contentsOf: url), let image = UIImage(data: data) { Task { await convert(image) } } } }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task { await importPhoto(item) }
            }
            .alert("Couldn't import photo", isPresented: Binding(
                get: { photoImportError != nil },
                set: { if !$0 { photoImportError = nil } }
            )) {
                Button("OK", role: .cancel) { photoImportError = nil }
            } message: {
                Text(photoImportError ?? "Try importing the picture from Files instead.")
            }
        }
    }
    private var dailyPicture: Puzzle? { let samples = store.puzzles.filter { $0.category != "My Creations" }; guard !samples.isEmpty else { return nil }; let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0; return samples[day % samples.count] }
    private var filtered:[Puzzle] { switch section { case "My Creations": return store.puzzles.filter{$0.category == "My Creations"}; case "Completed": return store.puzzles.filter{$0.progress>=1}; default: return store.puzzles.filter{$0.category != "My Creations"} } }
    private var header: some View { HStack { VStack(alignment:.leading,spacing:1){Text("COLOR BY RED // PIXEL STUDIO").font(.system(size:14,weight:.heavy,design:.monospaced)).tracking(1).foregroundStyle(.black);Text("Good day, artist").font(.system(size:30,weight:.bold,design:.rounded)).foregroundStyle(.black)};Spacer(); Menu { Button("Take a photo",systemImage:"camera"){showCamera = UIImagePickerController.isSourceTypeAvailable(.camera)}; Button("Import from Files",systemImage:"folder"){isImporting=true}; Button("Discover community art", systemImage:"square.stack.3d.up") { section = "Discover" }; Picker("Palette colors", selection: $colorCount) { ForEach([12,24,48,96], id: \.self) { Text("\($0) colors").tag($0) } }; Picker("Detail", selection: $detailLevel) { ForEach([36,56,80], id: \.self) { Text("\($0) detail").tag($0) } }; Button("Daily picture",systemImage:"sun.max"){if let p=dailyPicture {selected=p}} } label:{Image(systemName:"ellipsis").font(.title3.bold()).foregroundStyle(.white).frame(width:46,height:46).background(.black,in:Circle())} } }
    private func promo(_ title:String,subtitle:String,icon:String,tint:Color)->some View { VStack(alignment:.leading,spacing:12){Image(systemName:icon).font(.system(size:23,weight:.semibold));Text(title).font(.system(size:18,weight:.bold,design:.rounded));Text(subtitle).font(.system(size:12,weight:.medium)).opacity(0.83)}.foregroundStyle(.white).frame(maxWidth:.infinity,minHeight:138,alignment:.leading).padding(18).background(tint.gradient,in:RoundedRectangle(cornerRadius:5)).overlay(RoundedRectangle(cornerRadius:5).stroke(Color(red:0.20,green:0.22,blue:0.30),lineWidth:3)).shadow(color:tint.opacity(0.20),radius:5,y:4) }
    private func importPhoto(_ item: PhotosPickerItem) async {
        do {
            guard let pickedImage = try await item.loadTransferable(type: Image.self) else {
                photoImportError = "Photos didn't provide an image. Try choosing it again or import it from Files."
                return
            }
            let renderer = ImageRenderer(
                content: pickedImage.resizable().scaledToFit().frame(width: 768, height: 768).background(Color.white)
            )
            guard let image = renderer.uiImage else {
                photoImportError = "The selected image couldn't be prepared. Try importing it from Files."
                return
            }
            await convert(image)
        } catch {
            photoImportError = "Photos couldn't load that image. If it's stored in iCloud, wait for it to download, or import it from Files. Details: \(error.localizedDescription)"
        }
    }
    private func convert(_ image:UIImage) async { guard let puzzle=await PhotoConverter.convert(image,title:"My picture",colorCount:colorCount,detail:detailLevel) else{return}; await MainActor.run{var p=puzzle;p.id="photo-"+p.id;store.update(p);selected=p} }
    private func rename(_ puzzle:Puzzle){ let alert=UIAlertController(title:"Rename picture",message:nil,preferredStyle:.alert);alert.addTextField{$0.text=puzzle.title};alert.addAction(UIAlertAction(title:"Save",style:.default){_ in if let t=alert.textFields?.first?.text,!t.isEmpty {store.rename(puzzle.id,to:t)}});alert.addAction(UIAlertAction(title:"Cancel",style:.cancel)); UIApplication.shared.firstKeyWindow?.rootViewController?.present(alert,animated:true) }
}
struct ArtworkCard:View { var puzzle:Puzzle; var body:some View { VStack(alignment:.leading,spacing:10){ ZStack(alignment:.bottomTrailing){RoundedRectangle(cornerRadius:3).fill(Color.white).frame(height:155).overlay(RoundedRectangle(cornerRadius:3).stroke(Color(red:0.20,green:0.22,blue:0.30),lineWidth:3)); MiniArt(puzzle:puzzle).padding(14); if puzzle.progress>=1 {Image(systemName:"checkmark.seal.fill").font(.title2).foregroundStyle(.white,Color(red:0.39,green:0.58,blue:0.51)).padding(10)} else if puzzle.progress>0 {Text("\(Int(puzzle.progress*100))%").font(.caption.bold()).foregroundStyle(.black).padding(.horizontal,10).padding(.vertical,6).background(.white,in:Capsule()).padding(10)} }; HStack{VStack(alignment:.leading,spacing:3){Text(puzzle.title).font(.system(size:18,weight:.bold,design:.monospaced)).foregroundStyle(.black);Text(puzzle.category).font(.caption).foregroundStyle(Color(red:0.28,green:0.29,blue:0.32))};Spacer();Image(systemName:"arrow.up.right").foregroundStyle(.black)} }.padding(11).background(.white.opacity(0.86),in:RoundedRectangle(cornerRadius:4)).overlay(RoundedRectangle(cornerRadius:4).stroke(Color(red:0.20,green:0.22,blue:0.30),lineWidth:2)) } }
struct MiniArt:View {var puzzle:Puzzle;var body:some View{Canvas{ctx,size in let cw=size.width/CGFloat(puzzle.width),ch=size.height/CGFloat(puzzle.height);for c in puzzle.cells {let rect=CGRect(x:CGFloat(c.x)*cw,y:CGFloat(c.y)*ch,width:cw+0.5,height:ch+0.5);ctx.fill(Path(rect),with:.color(puzzle.palette[c.color].color))}}.aspectRatio(CGFloat(puzzle.width)/CGFloat(puzzle.height),contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:2))} }
extension UIApplication { var firstKeyWindow:UIWindow? {connectedScenes.compactMap{$0 as? UIWindowScene}.flatMap{$0.windows}.first{$0.isKeyWindow} } }

struct PixelGridBackdrop: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 24
            for y in stride(from: 0, to: size.height, by: step) {
                for x in stride(from: 0, to: size.width, by: step) where Int(x / step + y / step) % 2 == 0 {
                    context.fill(Path(CGRect(x: x, y: y, width: step, height: step)), with: .color(Color(red: 0.32, green: 0.36, blue: 0.42).opacity(0.035)))
                }
            }
        }.allowsHitTesting(false)
    }
}
