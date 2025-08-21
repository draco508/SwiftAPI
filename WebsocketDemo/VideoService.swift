//
//  VideoService.swift
//  WebsocketDemo
//
//  Created by ESGame on 19/8/25.
//

import Foundation
import Photos
import UIKit

struct VideoItem: Codable {
    let id: String
    let duration: String
    let thumbnailBase64: String
}

enum VideoFetchError: Error {
    case notAuthorized
    case fetchFailed
    case encodeFailed
}

class VideoService {
    static let shared = VideoService()
    private init() {}
    
    // MARK: - Public APIs
    
    /// Lấy video theo kiểu paging và trả về JSON string
    func getAllVideos(page: Int = 0, pageSize: Int? = nil) async throws -> String {
        try await ensureAuthorization()
        
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let assets = PHAsset.fetchAssets(with: .video, options: fetchOptions)
        
        var startIndex = 0
        var endIndex = assets.count
        
        if let pageSize = pageSize {
            startIndex = page * pageSize
            endIndex = min(startIndex + pageSize, assets.count)
            if startIndex >= endIndex { return "[]" }
        }
        
        var results: [VideoItem] = []
        for i in startIndex..<endIndex {
            let asset = assets.object(at: i)
            results.append(makeVideoItem(from: asset))
        }
        
        return try encodeJSON(results)
    }
    
    /// Lấy thông tin 1 video theo id
    func getVideoById(_ id: String) async throws -> String {
        try await ensureAuthorization()
        
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
        guard let asset = assets.firstObject else {
            throw VideoFetchError.fetchFailed
        }
        
        let item = makeVideoItem(from: asset)
        return try encodeJSON(item)
    }
    
    /// Lấy thông tin nhiều video theo danh sách id
    func getVideosByIds(_ ids: [String]) async throws -> String {
        try await ensureAuthorization()
        
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        if assets.count == 0 {
            return "[]"
        }
        
        var results: [VideoItem] = []
        assets.enumerateObjects { asset, _, _ in
            results.append(self.makeVideoItem(from: asset))
        }
        
        return try encodeJSON(results)
    }
    
    // MARK: - Private Helpers
    
    private func ensureAuthorization() async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard status == .authorized || status == .limited else {
            throw VideoFetchError.notAuthorized
        }
    }
    
    private func makeVideoItem(from asset: PHAsset) -> VideoItem {
        let imageManager = PHImageManager.default()
        let targetSize = CGSize(width: 160, height: 90)
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = true
        
        var thumbnailBase64 = ""
        imageManager.requestImage(for: asset,
                                  targetSize: targetSize,
                                  contentMode: .aspectFill,
                                  options: requestOptions) { image, _ in
            if let image = image,
               let imageData = image.jpegData(compressionQuality: 0.7) {
                thumbnailBase64 = imageData.base64EncodedString()
            }
        }
        
        let duration = Int(asset.duration)
        let minutes = duration / 60
        let seconds = duration % 60
        let durationStr = String(format: "%02d:%02d", minutes, seconds)
        
        return VideoItem(
            id: asset.localIdentifier,
            duration: durationStr,
            thumbnailBase64: thumbnailBase64
        )
    }
    
    private func encodeJSON<T: Encodable>(_ value: T) throws -> String {
        guard let jsonData = try? JSONEncoder().encode(value),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            throw VideoFetchError.encodeFailed
        }
        return jsonString
    }
}

// MARK: - Save & Load Local JSON
extension VideoService {
    
    /// Decode JSON string sang [VideoItem] và lưu xuống local file
    func saveVideoToLocal(json: String, fileName: String = "video.json") throws {
        // Decode JSON sang [VideoItem]
        guard let data = json.data(using: .utf8) else {
            throw VideoFetchError.encodeFailed
        }
        let decoder = JSONDecoder()
        let video = try decoder.decode(VideoItem.self, from: data)
        
        // Encode lại để lưu file (đảm bảo format chuẩn)
        let encodedData = try JSONEncoder().encode(video)
        
        // Lấy đường dẫn Documents/videos.json
        let fileURL = try localFileURL(fileName: fileName)
        
        try encodedData.write(to: fileURL, options: .atomic)
        print("✅ Saved \(video.id) video to: \(fileURL.path)")
    }
    
    /// Load [VideoItem] từ local file
    func loadVideoFromLocal(fileName: String = "videos.json") throws -> VideoItem {
        let fileURL = try localFileURL(fileName: fileName)
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        return try decoder.decode(VideoItem.self, from: data)
    }
    
    /// Helper lấy đường dẫn file trong Documents
    private func localFileURL(fileName: String) throws -> URL {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            throw VideoFetchError.encodeFailed
        }
        return docs.appendingPathComponent(fileName)
    }
}
