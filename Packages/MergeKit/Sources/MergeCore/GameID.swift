/// Uygulamadaki her oyun modunun kalıcı kimliği.
///
/// Kayıt dosyaları, istatistikler ve best skorlar bu kimlik üzerinden tutulur.
/// `rawValue` diskte saklandığı için mevcut değerler asla yeniden adlandırılmamalıdır.
public enum GameID: String, Codable, Sendable, CaseIterable, Hashable {
    case classic
    case connect
    case drop
}
