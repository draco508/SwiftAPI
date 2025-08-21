//
//  TestViewController.swift
//  WebsocketDemo
//
//  Created by ESGame on 19/8/25.
//

import UIKit
import WebKit

class TestViewController: UIViewController {
    
    @IBOutlet weak var clvListVideo: UICollectionView!
    
    private var listVideo: [VideoItem] = []
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupCollectionView()
        loadVideos()
        
    }
    
    private func setupCollectionView() {
        let nib = UINib(nibName: "VideoCell", bundle: nil)
        clvListVideo.register(nib, forCellWithReuseIdentifier: "VideoCell")
        
        clvListVideo.delegate = self
        clvListVideo.dataSource = self
        
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumLineSpacing = 8       // khoảng cách giữa các hàng
        layout.minimumInteritemSpacing = 8  // khoảng cách giữa các cột
        layout.sectionInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        clvListVideo.collectionViewLayout = layout
    }
    
    private func loadVideos() {
        Task { @MainActor in
            do {
                let json = try await VideoService.shared.getAllVideos(page: 0, pageSize: 10)
                print("Current thread: \(Thread.isMainThread)")
                print("✅ Video JSON:", json)
                videosFromJson(json)
            } catch {
                print("❌ Error:", error)
            }
        }
    }
    
    private func videosFromJson(_ json: String) {
        if let data = json.data(using: .utf8) {
            do {
                let items = try JSONDecoder().decode([VideoItem].self, from: data)
                listVideo = items
                clvListVideo.reloadData()
                print("✅ Count:", items.count)
            } catch {
                print("❌ Decode error:", error)
            }
        }
    }
    
    private func buildHTML(from json: String) -> String {
        return """
            <html>
            <head>
            <style>
            body { background: black; color: white; font-family: -apple-system; }
            .video { margin: 10px; display: inline-block; text-align: center; }
            img { width: 160px; height: 90px; border-radius: 8px; display: block; margin-bottom: 5px; }
            </style>
            <script>
            const videos = \(json);
            </script>
            </head>
            <body>
            <h2>All Videos</h2>
            <div id="container"></div>
            <script>
              const container = document.getElementById('container');
              videos.forEach(v => {
                const el = document.createElement('div');
                el.className = 'video';
                el.innerHTML = `<img src="data:image/jpeg;base64,${v.thumbnailBase64}"/> <p>${v.duration}</p>`;
                container.appendChild(el);
              });
            </script>
            </body>
            </html>
            """
    }

}

extension TestViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let layout = collectionViewLayout as! UICollectionViewFlowLayout
        let totalSpacing = layout.sectionInset.left + layout.sectionInset.right + layout.minimumInteritemSpacing
        let itemWidth = (collectionView.bounds.width - totalSpacing) / 2
        return CGSize(width: itemWidth, height: itemWidth * 0.75) // ví dụ tỉ lệ 4:3
    }
}

extension TestViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        
    }
}

extension TestViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return listVideo.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "VideoCell", for: indexPath) as? VideoCell else {
            return UICollectionViewCell()
        }
        
        cell.bindData(listVideo[indexPath.row])
        
        return cell
    }
    
    
}
