/// Aynı karede oluşan temaslardan çakışmasız birleşmeleri seçer.
///
/// Fizik adımında bir blok aynı anda birden fazla eş değerli blokla temas edebilir
/// (ör. üç tane 8 üst üste). Hakem her bloğu en fazla bir birleşmeye atar; böylece
/// "çift birleşme" (bir bloğun iki kez tüketilmesi) asla olmaz. Seçim tekrarlanabilir:
/// en yakın çiftler önce, eşitlikte küçük kimlik önce.
public enum MergeArbiter {
    public struct Contact: Equatable, Sendable {
        public let a: Int
        public let b: Int
        /// Merkezler arası uzaklık eksi yarıçaplar toplamı (negatif = iç içe).
        public let gap: Double

        public init(a: Int, b: Int, gap: Double) {
            self.a = min(a, b)
            self.b = max(a, b)
            self.gap = gap
        }
    }

    public static func select(_ contacts: [Contact]) -> [Contact] {
        let ordered = contacts.sorted {
            if $0.gap != $1.gap { return $0.gap < $1.gap }
            if $0.a != $1.a { return $0.a < $1.a }
            return $0.b < $1.b
        }
        var used = Set<Int>()
        var chosen: [Contact] = []
        for contact in ordered where !used.contains(contact.a) && !used.contains(contact.b) {
            used.insert(contact.a)
            used.insert(contact.b)
            chosen.append(contact)
        }
        return chosen
    }
}
