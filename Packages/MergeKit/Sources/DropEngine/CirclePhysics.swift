/// Drop Mode'un fizik çözücüsü: yerçekimi, daire-daire ve daire-duvar çarpışmaları.
///
/// Konum tabanlı (position-based) bir yöntem kullanır:
///  1. Hız ve yerçekimiyle yeni konum tahmin edilir.
///  2. Çakışmalar birkaç yinelemede konumlar itilerek çözülür (bloklar iç içe girmez).
///  3. Hız, konumdaki gerçek değişimden yeniden hesaplanır (bloklar doğal biçimde durur).
///
/// Saf Swift'tir ve sabit adımla çalışır; aynı girdi her cihazda aynı sonucu verir,
/// durum tamamen kaydedilip geri yüklenebilir ve testler simülatörsüz çalışır.
public enum CirclePhysics {
    public static func step(_ bodies: inout [DropBody], config: DropConfig) {
        let dt = config.timeStep
        guard !bodies.isEmpty else { return }

        var previous = [(x: Double, y: Double)]()
        previous.reserveCapacity(bodies.count)

        // 1. Tahmin.
        for index in bodies.indices {
            previous.append((bodies[index].x, bodies[index].y))
            var body = bodies[index]
            body.vy += config.gravity * dt
            let speed = body.speed
            if speed > config.maxSpeed {
                body.vx *= config.maxSpeed / speed
                body.vy *= config.maxSpeed / speed
            }
            body.x += body.vx * dt
            body.y += body.vy * dt
            body.age += dt
            bodies[index] = body
        }

        // 2. Çakışma çözümü.
        for _ in 0..<config.solverIterations {
            resolveContacts(&bodies)
            resolveWalls(&bodies, config: config)
        }

        // 3. Hızları konum değişiminden türet.
        for index in bodies.indices {
            var body = bodies[index]
            body.vx = (body.x - previous[index].x) / dt * config.damping
            body.vy = (body.y - previous[index].y) / dt * config.damping
            // Zemine değen blokta yatay kaymayı azalt (sürtünme).
            if body.y + body.radius >= config.height - 0.001 {
                body.vx *= 0.9
            }
            bodies[index] = body
        }
    }

    static func resolveContacts(_ bodies: inout [DropBody]) {
        let count = bodies.count
        guard count > 1 else { return }
        for i in 0..<(count - 1) {
            for j in (i + 1)..<count {
                let dx = bodies[j].x - bodies[i].x
                let dy = bodies[j].y - bodies[i].y
                let minDistance = bodies[i].radius + bodies[j].radius
                let distanceSquared = dx * dx + dy * dy
                guard distanceSquared < minDistance * minDistance else { continue }

                var distance = distanceSquared.squareRoot()
                var nx: Double
                var ny: Double
                if distance < 1e-9 {
                    // Tam üst üste: kimliğe göre tekrarlanabilir bir yön seç.
                    nx = (bodies[i].id < bodies[j].id) ? 1 : -1
                    ny = 0
                    distance = 0
                } else {
                    nx = dx / distance
                    ny = dy / distance
                }
                let overlap = minDistance - distance
                // Büyük blok daha ağır: kütle ∝ yarıçap².
                let mi = bodies[i].radius * bodies[i].radius
                let mj = bodies[j].radius * bodies[j].radius
                let total = mi + mj
                let shareI = mj / total
                let shareJ = mi / total
                bodies[i].x -= nx * overlap * shareI
                bodies[i].y -= ny * overlap * shareI
                bodies[j].x += nx * overlap * shareJ
                bodies[j].y += ny * overlap * shareJ
            }
        }
    }

    static func resolveWalls(_ bodies: inout [DropBody], config: DropConfig) {
        for index in bodies.indices {
            let r = bodies[index].radius
            if bodies[index].x < r { bodies[index].x = r }
            if bodies[index].x > config.width - r { bodies[index].x = config.width - r }
            if bodies[index].y > config.height - r { bodies[index].y = config.height - r }
        }
    }

    /// Merkezler arası uzaklık eksi yarıçaplar toplamı.
    public static func gap(_ a: DropBody, _ b: DropBody) -> Double {
        let dx = a.x - b.x
        let dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot() - a.radius - b.radius
    }
}
