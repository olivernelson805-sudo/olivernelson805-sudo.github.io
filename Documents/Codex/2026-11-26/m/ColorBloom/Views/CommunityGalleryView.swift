import PhotosUI
import SwiftUI
import UIKit

struct CommunityGalleryView: View {
    @State private var pictures: [CommunityPicture] = []
    @State private var isLoading = false
    @State private var loadingID: String?
    @State private var errorMessage: String?
    @State private var didLoad = false
    @State private var searchText = ""
    @State private var uploadSelection: PhotosPickerItem?
    @State private var uploadTitle = ""
    @State private var pendingPNG: Data?
    @State private var isPreparingUpload = false
    @State private var isUploading = false
    @State private var publicConsent = false
    @State private var uploadMessage: String?

    let colorCount: Int
    let detailLevel: Int
    let onPuzzleReady: (Puzzle) -> Void
    private let service = CommunityGalleryService()
    private let columns = [GridItem(.adaptive(minimum: 190), spacing: 16)]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("COMMUNITY PIXELS")
                        .font(.system(size: 15, weight: .black, design: .monospaced))
                        .foregroundStyle(.black)
                    Text("Share a PNG or color the community’s creations.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color(red: 0.25, green: 0.26, blue: 0.29))
                }
                Spacer()
                Button { Task { await refresh() } } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(.black, in: RoundedRectangle(cornerRadius: 4))
                }
                .accessibilityLabel("Refresh community gallery")
            }

            uploadPanel

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color(red: 0.62, green: 0.08, blue: 0.13))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
            }

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color(red: 0.25, green: 0.26, blue: 0.29))
                TextField("Search people’s creations", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(.black)
            }
            .padding(12)
            .background(.white, in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black.opacity(0.30), lineWidth: 1))

            if isLoading {
                ProgressView("Loading shared pictures…")
                    .tint(.black)
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else if filteredPictures.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: searchText.isEmpty ? "square.stack.3d.up" : "magnifyingglass")
                        .font(.system(size: 28))
                        .foregroundStyle(.black)
                    Text(didLoad ? (searchText.isEmpty ? "No pictures shared yet" : "No creations match that search") : "Loading the community gallery")
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(.black)
                    Text(searchText.isEmpty ? "Choose a PNG above to share it. The app turns it into a coloring puzzle on your iPad." : "Try another title or clear the search field.")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(red: 0.28, green: 0.29, blue: 0.32))
                        .multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black.opacity(0.24), lineWidth: 2))
            } else {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(filteredPictures) { picture in communityCard(picture) }
                }
            }
        }
        .padding(16)
        .background(Color(red: 0.95, green: 0.93, blue: 0.88), in: RoundedRectangle(cornerRadius: 6))
        .task { if !didLoad { await refresh() } }
        .onChange(of: uploadSelection) { _, item in
            guard let item else { return }
            Task { await preparePNG(from: item) }
        }
    }

    private var uploadPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SHARE A PNG")
                .font(.system(size: 13, weight: .black, design: .monospaced))
                .foregroundStyle(.black)
            Text("Name your pixels")
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(.black)
            HStack(spacing: 10) {
                TextField("Enter a name", text: $uploadTitle)
                    .textInputAutocapitalization(.sentences)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(.white, in: RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black.opacity(0.3), lineWidth: 1))
                PhotosPicker(selection: $uploadSelection, matching: .images, photoLibrary: .shared()) {
                    Label(pendingPNG == nil ? "Choose PNG" : "Change", systemImage: "photo")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 13)
                        .background(.black, in: RoundedRectangle(cornerRadius: 4))
                }
                .disabled(isPreparingUpload || isUploading)
            }
            if isPreparingUpload {
                Label("Preparing your picture…", systemImage: "arrow.triangle.2.circlepath")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black)
            } else if pendingPNG != nil {
                Label("PNG ready · up to 4 MB", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(red: 0.12, green: 0.43, blue: 0.24))
            }
            Button { publicConsent.toggle() } label: {
                HStack(alignment: .center, spacing: 9) {
                    Image(systemName: publicConsent ? "checkmark.square.fill" : "square")
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(publicConsent ? Color(red: 0.12, green: 0.43, blue: 0.24) : .black)
                    Text("I have permission to share this image publicly")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.black)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("I have permission to share this image publicly")
            .accessibilityAddTraits(publicConsent ? .isSelected : [])
            Button { Task { await upload() } } label: {
                HStack {
                    if isUploading { ProgressView().tint(.white) }
                    Text(isUploading ? "Sharing your PNG…" : "Upload to the gallery")
                    Spacer()
                    Image(systemName: "arrow.up.circle.fill")
                }
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .padding(13)
                .frame(maxWidth: .infinity)
                .background(.black, in: RoundedRectangle(cornerRadius: 4))
            }
            .disabled(isUploading || isPreparingUpload)
            .opacity(isUploading || isPreparingUpload ? 0.65 : 1)
            if let uploadMessage {
                Text(uploadMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(uploadMessage.hasPrefix("Your PNG") ? Color(red: 0.12, green: 0.43, blue: 0.24) : Color(red: 0.62, green: 0.08, blue: 0.13))
            }
            Text("Uploads are public to everyone using this gallery. Pictures are converted into puzzles on each device.")
                .font(.system(size: 11))
                .foregroundStyle(Color(red: 0.28, green: 0.29, blue: 0.32))
        }
        .padding(13)
        .background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black.opacity(0.22), lineWidth: 2))
    }

    private var filteredPictures: [CommunityPicture] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return pictures }
        return pictures.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    @ViewBuilder private func communityCard(_ picture: CommunityPicture) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            AsyncImage(url: service.imageURL(for: picture)) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                ZStack { Color(red: 0.94, green: 0.92, blue: 0.86); ProgressView().tint(.black) }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 140)
            .clipped()
            .background(.white)
            .overlay(Rectangle().stroke(Color.black.opacity(0.18), lineWidth: 1))

            Text(picture.title)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundStyle(.black)
                .lineLimit(2)
            Text(picture.createdAt.formatted(date: .abbreviated, time: .omitted))
                .font(.caption)
                .foregroundStyle(Color(red: 0.28, green: 0.29, blue: 0.32))
            Button { Task { await color(picture) } } label: {
                HStack {
                    if loadingID == picture.id { ProgressView().tint(.white) }
                    Text(loadingID == picture.id ? "Preparing…" : "Color this")
                    Spacer()
                    Image(systemName: "paintpalette.fill")
                }
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .padding(11)
                .background(.black, in: RoundedRectangle(cornerRadius: 4))
            }
            .disabled(loadingID != nil)
        }
        .padding(10)
        .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black.opacity(0.28), lineWidth: 2))
    }

    @MainActor private func preparePNG(from item: PhotosPickerItem) async {
        isPreparingUpload = true
        pendingPNG = nil
        uploadMessage = nil
        defer { isPreparingUpload = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data), let png = compressedPNG(from: image) else {
                throw CommunityGalleryError.invalidPNG
            }
            pendingPNG = png
        } catch {
            uploadMessage = error.localizedDescription
        }
    }

    private func compressedPNG(from image: UIImage) -> Data? {
        let maxBytes = 4 * 1024 * 1024
        let original = image.size
        guard original.width > 0, original.height > 0 else { return nil }
        for maxSide in [2048.0, 1536.0, 1200.0, 1024.0, 768.0, 512.0, 384.0] {
            let scale = min(1, maxSide / max(original.width, original.height))
            let size = CGSize(width: max(1, (original.width * scale).rounded()), height: max(1, (original.height * scale).rounded()))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = false
            let renderer = UIGraphicsImageRenderer(size: size, format: format)
            let data = renderer.pngData(actions: { _ in image.draw(in: CGRect(origin: .zero, size: size)) })
            if data.count <= maxBytes {
                return data
            }
        }
        return nil
    }

    @MainActor private func upload() async {
        guard let pendingPNG else {
            uploadMessage = "Choose a picture first."
            return
        }
        let title = uploadTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            uploadMessage = "Add a title for your picture."
            return
        }
        guard publicConsent else {
            uploadMessage = "Turn on public sharing permission before uploading."
            return
        }
        isUploading = true
        uploadMessage = nil
        defer { isUploading = false }
        do {
            try await service.upload(png: pendingPNG, title: title)
            uploadMessage = "Your PNG is on the community wall!"
            self.pendingPNG = nil
            uploadSelection = nil
            uploadTitle = ""
            publicConsent = false
            await refresh()
        } catch {
            uploadMessage = error.localizedDescription
        }
    }

    @MainActor private func refresh() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false; didLoad = true }
        do { pictures = try await service.list() }
        catch { pictures = []; errorMessage = error.localizedDescription }
    }

    @MainActor private func color(_ picture: CommunityPicture) async {
        guard loadingID == nil else { return }
        loadingID = picture.id
        errorMessage = nil
        defer { loadingID = nil }
        do {
            let data = try await service.download(picture)
            guard let image = UIImage(data: data), var puzzle = await PhotoConverter.convert(image, title: picture.title, colorCount: colorCount, detail: detailLevel) else {
                throw CommunityGalleryError.serverMessage("Color by Red couldn't convert this PNG. Try another image.")
            }
            puzzle.id = "community-" + UUID().uuidString
            PuzzleStore.shared.update(puzzle)
            onPuzzleReady(puzzle)
        } catch { errorMessage = error.localizedDescription }
    }
}
