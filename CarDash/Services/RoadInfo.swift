import CoreLocation
import Foundation
import MapKit

/// A posted speed limit, in the units on the real road sign (mph in the UK, km/h elsewhere).
struct SpeedLimit: Equatable {
    let value: Int
    let mph: Bool

    var kmh: Double { mph ? Double(value) * 1.609344 : Double(value) }

    /// Decodes the packed form: value * 2 + 1 if mph. Nil for 0 (unknown).
    init?(code: UInt64) {
        guard code > 1 else { return nil }
        value = Int(code / 2)
        mph = code % 2 == 1
    }
}

/// Speed limits and speed cameras from OpenStreetMap, packed into the app at build time
/// (see tools/roaddata). Everything is looked up on the phone: no servers, works offline.
@MainActor
final class RoadInfo: ObservableObject {
    @Published private(set) var speedLimit: SpeedLimit?      // for the road you're on
    @Published private(set) var cameraDistance: CLLocationDistance?
    @Published private(set) var cameraLimit: SpeedLimit?

    var camerasEnabled = true
    /// Called once per camera when it's coming up, for the spoken warning.
    var onCameraAhead: (() -> Void)?

    let hasData: Bool

    private struct Way {
        let limit: SpeedLimit
        let points: [CLLocationCoordinate2D]
        let minLat, maxLat, minLon, maxLon: Double
    }

    private struct Camera {
        let key: String
        let coordinate: CLLocationCoordinate2D
        let limit: SpeedLimit?
    }

    private struct Tile {
        let ways: [Way]
        let cameras: [Camera]
    }

    /// The packed region files (RoadData/*.cdr), memory-mapped, plus where each tile sits in them.
    private final class Store: @unchecked Sendable {
        struct Ref { let file: Int; let offset: Int; let length: Int }
        var files: [Data] = []
        var refs: [String: [Ref]] = [:]

        init() {
            guard let folder = Bundle.main.url(forResource: "RoadData", withExtension: nil),
                  let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            else { return }
            for url in urls where url.pathExtension == "cdr" {
                guard let data = try? Data(contentsOf: url, options: .alwaysMapped), data.count >= 8 else { continue }
                let fileIndex = files.count
                let ok: Bool = data.withUnsafeBytes { raw in
                    guard raw.count >= 8, raw[0] == 0x43, raw[1] == 0x44, raw[2] == 0x52, raw[3] == 0x32 else { return false } // "CDR2"
                    let count = Int(raw.loadUnaligned(fromByteOffset: 4, as: UInt32.self).littleEndian)
                    guard 8 + count * 16 <= raw.count else { return false }
                    for i in 0..<count {
                        let base = 8 + i * 16
                        let row = Int32(littleEndian: raw.loadUnaligned(fromByteOffset: base, as: Int32.self))
                        let col = Int32(littleEndian: raw.loadUnaligned(fromByteOffset: base + 4, as: Int32.self))
                        let offset = Int(raw.loadUnaligned(fromByteOffset: base + 8, as: UInt32.self).littleEndian)
                        let length = Int(raw.loadUnaligned(fromByteOffset: base + 12, as: UInt32.self).littleEndian)
                        guard offset + length <= raw.count else { continue }
                        refs["\(row)_\(col)", default: []].append(Ref(file: fileIndex, offset: offset, length: length))
                    }
                    return true
                }
                if ok { files.append(data) }
            }
        }
    }

    /// Reads varints from one tile's bytes, stopping safely at the end.
    private struct Reader {
        let raw: UnsafeRawBufferPointer
        var pos: Int
        let end: Int

        mutating func uint() -> UInt64? {
            var result: UInt64 = 0
            var shift: UInt64 = 0
            while pos < end, shift < 64 {
                let byte = raw[pos]
                pos += 1
                result |= UInt64(byte & 0x7F) << shift
                if byte < 0x80 { return result }
                shift += 7
            }
            return nil
        }

        mutating func int() -> Int64? {
            guard let u = uint() else { return nil }
            return Int64(bitPattern: u >> 1) ^ -Int64(bitPattern: u & 1)
        }
    }

    private static let tileSize = 0.05
    nonisolated private static let store = Store()

    private var tiles: [String: Tile] = [:]
    private var loading: Set<String> = []
    private var candidate: SpeedLimit?
    private var candidateCount = 0
    private var missCount = 0
    private var warned: Set<String> = []

    init() {
        hasData = !Self.store.files.isEmpty
    }

    func update(_ loc: CLLocation) {
        guard hasData, loc.horizontalAccuracy >= 0, loc.horizontalAccuracy < 60 else { return }
        let nearby = tilesAround(loc.coordinate)
        updateLimit(loc, nearby)
        updateCameras(loc, nearby)
    }

    // MARK: Speed limit

    private func updateLimit(_ loc: CLLocation, _ nearby: [Tile]) {
        let here = loc.coordinate
        let pad = 0.0004   // about 40 m
        let moving = loc.speed > 3 && loc.course >= 0
        var best: (score: Double, limit: SpeedLimit)?

        for tile in nearby {
            for way in tile.ways {
                guard here.latitude >= way.minLat - pad, here.latitude <= way.maxLat + pad,
                      here.longitude >= way.minLon - pad, here.longitude <= way.maxLon + pad else { continue }
                for i in 0..<(way.points.count - 1) {
                    let a = way.points[i], b = way.points[i + 1]
                    let d = Self.distance(from: here, toSegment: a, b)
                    guard d < 25 else { continue }
                    var score = d
                    if moving {
                        // Prefer the road running the way you're driving (either direction).
                        var diff = abs(Self.bearing(from: a, to: b) - loc.course).truncatingRemainder(dividingBy: 180)
                        if diff > 90 { diff = 180 - diff }
                        score += diff / 90 * 20
                    }
                    if best == nil || score < best!.score { best = (score, way.limit) }
                }
            }
        }

        guard let found = best?.limit else {
            missCount += 1
            if missCount >= 6 { speedLimit = nil }   // no known limit here
            return
        }
        missCount = 0
        // Change the sign only when two readings in a row agree, so junctions don't flicker.
        if found == speedLimit {
            candidate = nil
        } else if found == candidate {
            candidateCount += 1
            if candidateCount >= 2 || speedLimit == nil { speedLimit = found; candidate = nil }
        } else {
            candidate = found
            candidateCount = 1
            if speedLimit == nil { speedLimit = found }
        }
    }

    // MARK: Speed cameras

    private func updateCameras(_ loc: CLLocation, _ nearby: [Tile]) {
        guard camerasEnabled else {
            cameraDistance = nil
            cameraLimit = nil
            return
        }
        let here = CLLocation(latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude)
        let moving = loc.speed > 2 && loc.course >= 0
        var ahead: (distance: CLLocationDistance, camera: Camera)?

        for tile in nearby {
            for cam in tile.cameras {
                let d = here.distance(from: CLLocation(latitude: cam.coordinate.latitude, longitude: cam.coordinate.longitude))
                if d > 1200 { warned.remove(cam.key) }
                guard d < 600, moving else { continue }
                var diff = abs(Self.bearing(from: loc.coordinate, to: cam.coordinate) - loc.course)
                if diff > 180 { diff = 360 - diff }
                guard diff < 35 || d < 40 else { continue }   // only cameras in front of you
                if ahead == nil || d < ahead!.distance { ahead = (d, cam) }
            }
        }

        guard let ahead else {
            cameraDistance = nil
            cameraLimit = nil
            return
        }
        cameraDistance = ahead.distance
        cameraLimit = ahead.camera.limit
        if ahead.distance < 500, warned.insert(ahead.camera.key).inserted {
            onCameraAhead?()
        }
    }

    // MARK: Tiles

    private func tilesAround(_ c: CLLocationCoordinate2D) -> [Tile] {
        let row = Int(floor(c.latitude / Self.tileSize))
        let col = Int(floor(c.longitude / Self.tileSize))
        var found: [Tile] = []
        for r in (row - 1)...(row + 1) {
            for k in (col - 1)...(col + 1) {
                let key = "\(r)_\(k)"
                if let tile = tiles[key] {
                    found.append(tile)
                } else if !loading.contains(key) {
                    load(key)
                }
            }
        }
        if tiles.count > 60 {   // keep memory small on long drives
            let keep = Set((row - 2...row + 2).flatMap { r in (col - 2...col + 2).map { "\(r)_\($0)" } })
            tiles = tiles.filter { keep.contains($0.key) }
        }
        return found
    }

    private func load(_ key: String) {
        loading.insert(key)
        Task.detached(priority: .utility) {
            let tile = Self.readTile(key)
            await MainActor.run {
                self.tiles[key] = tile
                self.loading.remove(key)
            }
        }
    }

    /// Decodes one tile from every region file that has it (neighbouring regions overlap at borders).
    nonisolated private static func readTile(_ key: String) -> Tile {
        var ways: [Way] = []
        var cameras: [Camera] = []
        for ref in store.refs[key] ?? [] {
            store.files[ref.file].withUnsafeBytes { raw in
                var r = Reader(raw: raw, pos: ref.offset, end: ref.offset + ref.length)
                guard let wayCount = r.uint() else { return }
                for _ in 0..<wayCount {
                    guard let code = r.uint(), let count = r.uint(), count < 100_000 else { return }
                    var pts: [CLLocationCoordinate2D] = []
                    pts.reserveCapacity(Int(count))
                    var lat: Int64 = 0, lon: Int64 = 0
                    var minLat = 90.0, maxLat = -90.0, minLon = 180.0, maxLon = -180.0
                    for _ in 0..<count {
                        guard let dLat = r.int(), let dLon = r.int() else { return }
                        lat += dLat
                        lon += dLon
                        let p = CLLocationCoordinate2D(latitude: Double(lat) / 1e5, longitude: Double(lon) / 1e5)
                        minLat = min(minLat, p.latitude); maxLat = max(maxLat, p.latitude)
                        minLon = min(minLon, p.longitude); maxLon = max(maxLon, p.longitude)
                        pts.append(p)
                    }
                    if pts.count >= 2, let limit = SpeedLimit(code: code) {
                        ways.append(Way(limit: limit, points: pts,
                                        minLat: minLat, maxLat: maxLat, minLon: minLon, maxLon: maxLon))
                    }
                }
                guard let camCount = r.uint() else { return }
                for _ in 0..<camCount {
                    guard let lat = r.int(), let lon = r.int(), let code = r.uint() else { return }
                    cameras.append(Camera(key: "\(lat)_\(lon)",
                                          coordinate: CLLocationCoordinate2D(latitude: Double(lat) / 1e5,
                                                                             longitude: Double(lon) / 1e5),
                                          limit: SpeedLimit(code: code)))
                }
            }
        }
        return Tile(ways: ways, cameras: cameras)
    }

    // MARK: Geometry

    nonisolated private static func distance(from p: CLLocationCoordinate2D,
                                             toSegment a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> CLLocationDistance {
        let pp = MKMapPoint(p), pa = MKMapPoint(a), pb = MKMapPoint(b)
        let dx = pb.x - pa.x, dy = pb.y - pa.y
        let len2 = dx * dx + dy * dy
        var t = len2 > 0 ? ((pp.x - pa.x) * dx + (pp.y - pa.y) * dy) / len2 : 0
        t = max(0, min(1, t))
        return pp.distance(to: MKMapPoint(x: pa.x + t * dx, y: pa.y + t * dy))
    }

    nonisolated private static func bearing(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let lat1 = a.latitude * .pi / 180, lat2 = b.latitude * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let deg = atan2(y, x) * 180 / .pi
        return deg < 0 ? deg + 360 : deg
    }
}
