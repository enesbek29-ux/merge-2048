# MERGE 2048

Premium iOS sayı bulmaca koleksiyonu. *Merge. Think. Reach Higher.*

Mimari: [MERGE 2048 – Teknik Mimari Dokümanı](https://claude.ai/artifact/JBNgx3TKBemRM7eHj7YQDu)

## Açma ve çalıştırma

1. `MERGE2048.xcodeproj` dosyasını Xcode ile aç (Xcode 16 veya üstü).
2. **Signing & Capabilities** sekmesinde kendi Team'ini seç ve gerekiyorsa
   Bundle Identifier'ı değiştir (varsayılan: `com.enesbekci.merge2048`).
3. `MERGE2048` şemasını seç, bir iPhone simülatörü seç ve **Run** (⌘R).
4. Tüm testler için **Test** (⌘U). Şema paket testlerini ve UI testlerini birlikte çalıştırır.

Proje dosyası açılmazsa yedek yol: `brew install xcodegen && xcodegen generate`.

Komut satırından yalnızca oyun motoru testleri (Mac veya Linux):

```
cd Packages/MergeKit && swift test
```

## Bilgisayarda Xcode yoksa

Her push'ta GitHub Actions (`.github/workflows/ios.yml`) GitHub'ın Mac sunucusunda:
1. Paket testlerini macOS'ta çalıştırır (`swift test`),
2. Uygulamayı iOS Simulator için derler ve UI testlerini çalıştırır.
Sonuçlar deponun **Actions** sekmesinde; xcresult ve derleme günlüğü artifact olarak saklanır.

## Klasör yapısı

```
App/                  Uygulama kabuğu: sekmeler (Ana Sayfa, Oyunlar, İstatistikler, Ayarlar), servisler, varlıklar, TR/EN metinler
Config/Info.plist     Launch screen ve şifreleme beyanı (geri kalanı build ayarlarından üretilir)
docs/AppStore.md      App Store metinleri (TR/EN), gizlilik formu ve yayın adımları
Packages/MergeKit/    Bütün oyun ve özellik kodu
  Sources/MergeCore        GameID, GameEvent, GameEngine, GameEventObserver, SeededRandom, GameSummary
  Sources/ClassicEngine    Saf Swift Classic 2048 motoru (UI yok)
  Sources/ConnectEngine    Saf Swift Connect 2248 motoru (UI yok)
  Sources/DropEngine       Saf Swift Drop Mode motoru + deterministik daire fiziği (UI yok)
  Sources/Persistence      SnapshotStore (JSON, mod başına dosya), RecordStore (SwiftData)
  Sources/Progression      Başarımlar ve günlük hedef (JSON, cihazda)
  Sources/Preferences      Kullanıcı ayarları (UserDefaults)
  Sources/Feedback         Kodla sentezlenen ses efektleri ve titreşim
  Sources/DesignSystem     Renkler, tipografi, taş renkleri, LayoutMetrics, bileşenler
  Sources/GameShell        Ortak oyun iskeleti: üst çubuk, duraklat/sonuç kartları, SessionCoordinator
  Sources/ClassicFeature   Classic ekranı ve ViewModel
  Sources/ConnectFeature   Connect ekranı, sürükleme ve ViewModel
  Sources/DropFeature      Drop ekranı (Canvas), kare saati ve ViewModel
  Sources/StatsFeature     İstatistikler (Swift Charts) ve başarım listesi
  Sources/SettingsFeature  Ayarlar, kurallar, gizlilik
  Tests/                   Her hedefin testleri
MERGE2048UITests/     Uçtan uca duman testleri (her mod + sekmeler)
```

## Aşama durumu

Linux'ta çalışan testler: 103 motor, çekirdek, kayıt, başarım, ayar ve ses testi + 38 ViewModel ve istatistik testi (toplam 141). Her push'ta GitHub Actions bunları macOS'ta ve uygulamayı iOS Simulator'da UI testleriyle birlikte çalıştırır.

| Aşama | Durum |
| --- | --- |
| 1 – Altyapı + Classic 2048 | Tamam; iOS Simulator'da derlendi, UI testi geçti |
| 2 – Connect 2248 | Tamam; iOS Simulator'da derlendi, UI testi geçti |
| 3 – Drop Mode | Tamam; iOS Simulator'da derlendi, UI testi geçti |
| 4 – Ana uygulama entegrasyonu | Tamam: sekmeler, istatistik, başarımlar, günlük hedef, ayarlar |
| 5 – Son düzenlemeler | Ses, titreşim, gizlilik bildirimi, App Store metinleri hazır; görsel tasarım turu bekliyor |
