import UIKit
import Vision

enum TextRecognizer {
    /// 在设备上离线识别文字，在主线程按从上到下、从左到右的顺序回传。
    static func recognize(_ image: UIImage, completion: @escaping (Result<[String], Error>) -> Void) {
        guard let cgImage = image.cgImage else { return completion(.success([])) }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result<[String], Error> {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["zh-Hans", "en-US"]
                request.usesLanguageCorrection = false
                try VNImageRequestHandler(cgImage: cgImage, orientation: orientation).perform([request])
                return Self.rows(request.results ?? [])
            }
            DispatchQueue.main.async { completion(result) }
        }
    }

    /// 同一行的标签和日期常被识别成两块，这里重新拼成一行。
    private static func rows(_ observations: [VNRecognizedTextObservation]) -> [String] {
        // Vision 坐标的原点在左下角。
        let sorted = observations.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
        var rows: [[VNRecognizedTextObservation]] = []
        for observation in sorted {
            if let first = rows.last?.first,
               first.boundingBox.midY - observation.boundingBox.midY < first.boundingBox.height / 2 {
                rows[rows.count - 1].append(observation)
            } else {
                rows.append([observation])
            }
        }
        return rows.map { row in
            row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: " ")
        }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
