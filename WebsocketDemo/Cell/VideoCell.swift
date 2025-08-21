//
//  VideoCell.swift
//  WebsocketDemo
//
//  Created by ESGame on 20/8/25.
//

import UIKit

class VideoCell: UICollectionViewCell {

    @IBOutlet weak var ivThumb: UIImageView!
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
    }
    
    func bindData(_ data: VideoItem) {
        ivThumb.loadImage(data.thumbnailBase64)
    }

}


extension UIImageView {
    /// Set image từ Base64 string
    func loadImage(_ base64: String) {
        DispatchQueue.global(qos: .background).async {
            if let data = Data(base64Encoded: base64, options: .ignoreUnknownCharacters),
               let image = UIImage(data: data) {
                DispatchQueue.main.async {
                    self.image = image
                }
            } else {
                DispatchQueue.main.async {
                    self.image = nil
                }
            }
        }
    }
}
