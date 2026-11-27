import Foundation

struct CommunityPicture: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let createdAt: Date
}

enum CommunityGalleryError: LocalizedError {
    case serverMessage(String)
    case badResponse
    case invalidPNG

    var errorDescription: String? {
        switch self {
        case .serverMessage(let message): return message
        case .badResponse: return "The community gallery returned an unexpected response."
        case .invalidPNG: return "That image couldn't be prepared as a PNG. Choose another picture and try again."
        }
    }
}

struct CommunityGalleryService {
    static let siteAddress = "https://colorbyredserver.netlify.app"
    private var rootURL: URL { URL(string: Self.siteAddress)! }

    func list() async throws -> [CommunityPicture] {
        let (data, response) = try await URLSession.shared.data(from: endpoint(function: "gallery"))
        guard let http = response as? HTTPURLResponse else { throw CommunityGalleryError.badResponse }
        guard (200..<300).contains(http.statusCode) else { throw serverError(data) }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let value = try decoder.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: value) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: value) { return date }
            throw DecodingError.dataCorruptedError(in: try decoder.singleValueContainer(), debugDescription: "Invalid upload date")
        }
        return try decoder.decode([CommunityPicture].self, from: data)
    }

    func download(_ picture: CommunityPicture) async throws -> Data {
        var components = URLComponents(url: endpoint(function: "image"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "id", value: picture.id)]
        guard let url = components?.url else { throw CommunityGalleryError.badResponse }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse else { throw CommunityGalleryError.badResponse }
        guard (200..<300).contains(http.statusCode) else { throw CommunityGalleryError.serverMessage("Couldn't download that PNG (\(http.statusCode)).") }
        guard data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]) else { throw CommunityGalleryError.invalidPNG }
        return data
    }

    func upload(png: Data, title: String) async throws {
        guard png.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]) else { throw CommunityGalleryError.invalidPNG }
        let boundary = "ColorByRed-\(UUID().uuidString)"
        var body = Data()
        func append(_ value: String) { body.append(contentsOf: value.utf8) }
        append("--\(boundary)\r\nContent-Disposition: form-data; name=\"title\"\r\n\r\n\(title)\r\n")
        append("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"picture.png\"\r\nContent-Type: image/png\r\n\r\n")
        body.append(png)
        append("\r\n--\(boundary)--\r\n")

        var request = URLRequest(url: endpoint(function: "upload"))
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.upload(for: request, from: body)
        guard let http = response as? HTTPURLResponse else { throw CommunityGalleryError.badResponse }
        guard (200..<300).contains(http.statusCode) else { throw serverError(data) }
    }

    func imageURL(for picture: CommunityPicture) -> URL? {
        var components = URLComponents(url: endpoint(function: "image"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "id", value: picture.id)]
        return components?.url
    }

    private func endpoint(function: String) -> URL {
        rootURL.appending(path: ".netlify/functions/\(function)")
    }

    private func serverError(_ data: Data) -> Error {
        if let body = try? JSONDecoder().decode([String: String].self, from: data), let message = body["error"] {
            return CommunityGalleryError.serverMessage(message)
        }
        return CommunityGalleryError.badResponse
    }
}
