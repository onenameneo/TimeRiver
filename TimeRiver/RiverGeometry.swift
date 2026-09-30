import Foundation
import simd

/// Deterministic geometry shared by the renderer and the geometry regression executable.
enum RiverGeometry {
    static let resolution = 56
    static func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
    static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
    static func channel(_ z: Float) -> Float { -0.65 + sin(z * 0.9) * 0.78 + z * 0.19 }
    static func bed(_ z: Float) -> Float { 0.06 + (5 - z) * 0.066 }
    static func height(_ x: Float, _ z: Float) -> Float {
        let d = abs(x - channel(z))
        let ridge = 2.25 * exp(-((x + 3.05) * (x + 3.05) / 2.6 + (z + 2.8) * (z + 2.8) / 4.6))
            + 1.9 * exp(-((x - 2.7) * (x - 2.7) / 2.3 + (z + 2.8) * (z + 2.8) / 3.5))
            + 0.58 * exp(-((x + 3.5) * (x + 3.5) / 2.8 + (z - 1.8) * (z - 1.8) / 3.2))
        let folds = (sin(x * 2.2 + z * 0.9) * 0.07 + sin(z * 2.8 - x * 0.6) * 0.045) * smooth(0.4, 1.5, d)
        let basin = 1 - 0.62 * exp(-((x - 0.5) * (x - 0.5) / 6 + (z - 2) * (z - 2) / 4))
        return bed(z) - 0.20 + (0.70 + ridge + folds) * smooth(0.08, 1.8, d) * basin
    }
    static func halfWidth(_ z: Float) -> Float {
        let corner = max(0, abs(z) - 3.85)
        return 3.85 + sqrt(max(0, 1.15 * 1.15 - corner * corner))
    }
    static func water(_ x: Float, _ z: Float, progress p: Float) -> (level: Float, mask: Float) {
        let length = mix(0.03, 1.15, smooth(0, 1, p)) + 5.3 * smooth(1, 2, p) + 4 * smooth(2, 3, p)
        let width = 0.74 * smooth(0.12, 1, p) - 0.29 * smooth(1, 2, p) + 0.49 * smooth(2, 3, p) + 0.6 * smooth(3, 4, p)
        let pond = (hypot((x - channel(-3.5)) / 1.0, (z + 3.5) / 0.85) - 1) * 0.7
        var river = max(abs(x - channel(z)) - width, max(-3.92 - z, z - (-3.5 + length)))
        river = mix(pond, river, smooth(1, 1.8, p))
        if p < 1 { river = pond + (1 - smooth(0.1, 1, p)) * 0.74 }
        let lake = hypot((x - 0.25) / 3.1, (z - 1.8) / 2.7) - smooth(3, 4, p)
        var mask = min(river, lake * 2.3 + (1 - smooth(3, 4, p)) * 8)
        mask = mix(mask, -10, smooth(4, 5, p))
        var level = bed(z) + 0.035 + 0.12 * smooth(2, 3, p)
        level = mix(level, max(level, 0.71), smooth(3, 4, p))
        return (mix(level, 1.57, smooth(4, 5, p)), mask)
    }

    struct Mesh {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        var materials: [UInt32] = []
        mutating func triangle(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, material: UInt32,
                               smoothNormals: Bool = false) {
            let cross = simd_cross(b - a, c - a)
            guard simd_length_squared(cross) > 1e-12 else { return }
            let start = UInt32(positions.count)
            positions += [a, b, c]
            if smoothNormals {
                normals += [a, b, c].map { p in
                    let e: Float = 0.025
                    return simd_normalize(SIMD3(height(p.x - e, p.z) - height(p.x + e, p.z),
                                               2 * e, height(p.x, p.z - e) - height(p.x, p.z + e)))
                }
            } else { normals += Array(repeating: simd_normalize(cross), count: 3) }
            indices += [start, start + 1, start + 2]
            materials.append(material)
        }
    }

    static let vertices: [SIMD3<Float>] = {
        (0...resolution).flatMap { j in
            (0...resolution).map { i in
                let z = -5 + Float(j) * 10 / Float(resolution)
                let center = channel(z), edge = halfWidth(z)
                let t = Float(i) / Float(resolution / 2)
                let x = i <= resolution / 2 ? mix(-edge, center, t) : mix(center, edge, t - 1)
                return SIMD3(x, height(x, z), z)
            }
        }
    }()
    static let triangles: [(Int, Int, Int)] = {
        (0..<resolution).flatMap { j in
            (0..<resolution).flatMap { i -> [(Int, Int, Int)] in
                let a = j * (resolution + 1) + i, b = a + 1, c = a + resolution + 1, d = c + 1
                return (i + j).isMultiple(of: 2) ? [(a, c, d), (a, d, b)] : [(a, c, b), (b, c, d)]
            }
        }
    }()
    static var perimeter: [Int] {
        let n = resolution
        return (0...n).map { $0 } + (1...n).map { $0 * (n + 1) + n }
            + (0..<n).reversed().map { n * (n + 1) + $0 }
            + (1..<n).reversed().map { $0 * (n + 1) }
    }
    static func terrain() -> Mesh {
        var mesh = Mesh()
        for (a, b, c) in triangles {
            let p = (vertices[a] + vertices[b] + vertices[c]) / 3
            let distance = abs(p.x - channel(p.z))
            let material: UInt32 = distance < 1.2 ? 0 : p.y > 1.65 ? 3 : p.y > 0.85 ? 2 : 1
            mesh.triangle(vertices[a], vertices[b], vertices[c], material: material, smoothNormals: true)
        }
        // Vertical, rounded perimeter: three geological strata close the terrain down to its base.
        let edge = perimeter
        for i in edge.indices {
            let a = vertices[edge[i]], b = vertices[edge[(i + 1) % edge.count]]
            for band in 0..<3 {
                let topA: Float = band == 0 ? a.y : -Float(band - 1) * 0.30 - 0.08
                let topB: Float = band == 0 ? b.y : -Float(band - 1) * 0.30 - 0.08
                let bottom = -Float(band) * 0.30 - 0.08
                let aa = SIMD3(a.x, topA, a.z), bb = SIMD3(b.x, topB, b.z)
                let cc = SIMD3(b.x, bottom, b.z), dd = SIMD3(a.x, bottom, a.z)
                mesh.triangle(aa, bb, cc, material: UInt32(4 + band))
                mesh.triangle(aa, cc, dd, material: UInt32(4 + band))
            }
        }
        return mesh
    }
    static func waterWalls(progress: Float) -> Mesh {
        var mesh = Mesh()
        let edge = perimeter
        for i in edge.indices {
            var a = vertices[edge[i]], b = vertices[edge[(i + 1) % edge.count]]
            let wa = water(a.x, a.z, progress: progress), wb = water(b.x, b.z, progress: progress)
            let da = max(a.y - wa.level, wa.mask), db = max(b.y - wb.level, wb.mask)
            if da >= 0 && db >= 0 { continue }
            if da > 0 { a += (b - a) * (da / (da - db)) }
            else if db > 0 { b = a + (b - a) * (da / (da - db)) }
            let topA = SIMD3(a.x, water(a.x, a.z, progress: progress).level + 0.012, a.z)
            let topB = SIMD3(b.x, water(b.x, b.z, progress: progress).level + 0.012, b.z)
            mesh.triangle(topA, topB, b, material: 2)
            mesh.triangle(topA, b, a, material: 2)
        }
        return mesh
    }
    static func waterMesh(progress: Float) -> Mesh {
        let p = progress.isFinite ? min(5, max(0, progress)) : 0
        var mesh = Mesh()
        guard p > 0.02 else { return mesh }
        for (a, b, c) in triangles {
            let input = [vertices[a], vertices[b], vertices[c]].map { v -> (point: SIMD3<Float>, distance: Float, depth: Float) in
                let w = water(v.x, v.z, progress: p)
                return (SIMD3(v.x, w.level + 0.012, v.z), max(v.y - w.level, w.mask), w.level - v.y)
            }
            var polygon: [SIMD3<Float>] = []
            for i in 0..<3 {
                let a = input[i], b = input[(i + 1) % 3]
                if a.distance <= 0 { polygon.append(a.point) }
                if (a.distance <= 0) != (b.distance <= 0) {
                    let t = a.distance / (a.distance - b.distance)
                    polygon.append(a.point + (b.point - a.point) * t)
                }
            }
            guard polygon.count >= 3 else { continue }
            let depth = input.reduce(Float(0)) { $0 + $1.depth } / 3
            for i in 1..<(polygon.count - 1) {
                mesh.triangle(polygon[0], polygon[i], polygon[i + 1], material: depth < 0.16 ? 0 : depth < 0.55 ? 1 : 2)
            }
        }
        return mesh
    }
}
