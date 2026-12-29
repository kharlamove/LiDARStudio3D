import Foundation
import ARKit
import Combine
import simd

@MainActor
final class ScannerModel: NSObject, ObservableObject {
    let session = ARSession()
    @Published private(set) var isScanning = false
    @Published private(set) var pointCount = 0
    @Published private(set) var vertexCount = 0
    @Published private(set) var faceCount = 0
    @Published private(set) var statusText = ""
    @Published var showError = false
    @Published var errorMessage = ""

    private var points: [SIMD3<Float>] = []
    private var meshChunks: [UUID: MeshChunk] = [:]
    private let maxPoints = 1_000_000

    override init() {
        super.init()
        session.delegate = self
    }

    func startScan() {
        guard ARWorldTrackingConfiguration.isSupported else {
            fail(NSLocalizedString("error_arkit_unsupported", comment: "")); return
        }
        let config = ARWorldTrackingConfiguration()
        config.worldAlignment = .gravity
        config.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        config.planeDetection = [.horizontal, .vertical]
        session.run(config, options: [.resetTracking, .removeExistingAnchors])
        isScanning = true
        statusText = NSLocalizedString("status_scanning", comment: "")
    }

    func stopScan() {
        session.pause()
        isScanning = false
        statusText = NSLocalizedString("status_complete", comment: "")
    }

    func resetScan() {
        guard !isScanning else { return }
        points.removeAll()
        meshChunks.removeAll()
        pointCount = 0; vertexCount = 0; faceCount = 0
        statusText = NSLocalizedString("status_reset", comment: "")
    }

    func exportPointCloud() throws -> URL {
        guard !points.isEmpty else { throw ScanError.noPoints }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LiDARStudio_points.ply")
        var text = "ply\nformat ascii 1.0\nelement vertex \(points.count)\nproperty float x\nproperty float y\nproperty float z\nproperty uchar red\nproperty uchar green\nproperty uchar blue\nend_header\n"
        for p in points { text += "\(p.x) \(p.y) \(p.z) 190 220 235\n" }
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func exportMeshOBJ() throws -> URL {
        let chunks = Array(meshChunks.values)
        let vertices = chunks.flatMap(\.vertices)
        let faces = chunks.flatMap(\.faces)
        guard !vertices.isEmpty, !faces.isEmpty else { throw ScanError.noMesh }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LiDARStudio_mesh.obj")
        var text = "# LiDAR Studio 3D\n"
        for v in vertices { text += "v \(v.x) \(v.y) \(v.z)\n" }
        var offset = 0
        for chunk in chunks {
            for f in chunk.faces { text += "f \(f.0 + offset + 1) \(f.1 + offset + 1) \(f.2 + offset + 1)\n" }
            offset += chunk.vertices.count
        }
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func present(_ error: Error) { fail(error.localizedDescription) }
    private func fail(_ message: String) { errorMessage = message; showError = true }

    private func updateMesh(_ anchor: ARMeshAnchor) {
        let geo = anchor.geometry
        var vertices: [SIMD3<Float>] = []
        for i in 0..<geo.vertices.count {
            let v = geo.vertices[i]
            let world = anchor.transform * SIMD4<Float>(v.x, v.y, v.z, 1)
            vertices.append(SIMD3<Float>(world.x, world.y, world.z))
        }
        var faces: [(Int, Int, Int)] = []
        for i in 0..<geo.faces.count {
            let base = i * geo.faces.indexCountPerPrimitive
            if geo.faces.indexCountPerPrimitive >= 3 {
                faces.append((Int(geo.faces.index(at: base)),
                              Int(geo.faces.index(at: base + 1)),
                              Int(geo.faces.index(at: base + 2))))
            }
        }
        meshChunks[anchor.identifier] = MeshChunk(vertices: vertices, faces: faces)
        vertexCount = meshChunks.values.reduce(0) { $0 + $1.vertices.count }
        faceCount = meshChunks.values.reduce(0) { $0 + $1.faces.count }
    }
}

private struct MeshChunk {
    let vertices: [SIMD3<Float>]
    let faces: [(Int, Int, Int)]
}

private enum ScanError: LocalizedError {
    case noPoints, noMesh
    var errorDescription: String? {
        switch self {
        case .noPoints: return NSLocalizedString("error_no_points", comment: "")
        case .noMesh: return NSLocalizedString("error_no_mesh", comment: "")
        }
    }
}

extension ScannerModel: ARSessionDelegate {
    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let framePoints = frame.rawFeaturePoints?.points ?? []
        Task { @MainActor [weak self] in
            guard let self, self.isScanning, self.points.count < self.maxPoints else { return }
            let stride = max(1, framePoints.count / 2500)
            for i in Swift.stride(from: 0, to: framePoints.count, by: stride) {
                if self.points.count >= self.maxPoints { break }
                self.points.append(framePoints[i])
            }
            self.pointCount = self.points.count
        }
    }

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) { handle(anchors) }
    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) { handle(anchors) }

    private nonisolated func handle(_ anchors: [ARAnchor]) {
        for case let mesh as ARMeshAnchor in anchors {
            Task { @MainActor [weak self] in
                guard let self, self.isScanning else { return }
                self.updateMesh(mesh)
            }
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        Task { @MainActor [weak self] in self?.present(error) }
    }
}
