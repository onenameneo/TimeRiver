import Foundation
import simd

@main enum RiverGeometryChecks {
    static func main() {
        let terrain = RiverGeometry.terrain()
        validate(terrain)
        precondition(terrain.materials.count == terrain.indices.count / 3)
        var areas: [Float] = []
        for stage in 0...5 {
            let mesh = RiverGeometry.waterMesh(progress: Float(stage))
            validate(mesh)
            validate(RiverGeometry.waterWalls(progress: Float(stage)))
            var area: Float = 0
            for i in stride(from: 0, to: mesh.indices.count, by: 3) {
                let a = mesh.positions[Int(mesh.indices[i])]
                let b = mesh.positions[Int(mesh.indices[i + 1])]
                let c = mesh.positions[Int(mesh.indices[i + 2])]
                let normal = simd_cross(b - a, c - a)
                precondition(normal.y > 0, "Water winding must face up")
                area += normal.y / 2
                for p in [a, b, c] {
                    precondition(abs(p.x) <= 5.001 && abs(p.z) <= 5.001)
                    if stage == 5 { precondition(abs(p.y - 1.582) < 0.001) }
                }
            }
            areas.append(area)
            print("stage=\(stage) triangles=\(mesh.indices.count / 3) area=\(area)")
        }
        precondition(areas[0] == 0)
        for i in 1..<areas.count { precondition(areas[i] > areas[i - 1], "Stage coverage must grow") }
        precondition(areas[5] > 75)
        for p in stride(from: Float(0), through: 5, by: 0.025) { validate(RiverGeometry.waterMesh(progress: p)) }
        precondition(RiverGeometry.waterMesh(progress: .nan).indices.isEmpty)
        precondition(RiverGeometry.waterMesh(progress: -1).indices.isEmpty)
        let again = RiverGeometry.waterMesh(progress: 3)
        precondition(again.positions == RiverGeometry.waterMesh(progress: 3).positions)
        print("PASS: terrain, six stages, 201 transition meshes, finite normals, upward water, boundaries, deterministic return")
    }
    static func validate(_ mesh: RiverGeometry.Mesh) {
        precondition(mesh.positions.count == mesh.normals.count)
        precondition(mesh.materials.count * 3 == mesh.indices.count)
        for p in mesh.positions + mesh.normals { precondition(p.x.isFinite && p.y.isFinite && p.z.isFinite) }
        for n in mesh.normals { precondition(abs(simd_length(n) - 1) < 0.001) }
        for i in mesh.indices { precondition(Int(i) < mesh.positions.count) }
    }
}
