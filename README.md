# MERGE 2048

Premium iOS sayı bulmaca koleksiyonu. *Merge. Think. Reach Higher.*

Mimari: [MERGE 2048 – Teknik Mimari Dokümanı](https://claude.ai/artifact/JBNgx3TKBemRM7eHj7YQDu)

## Açma ve çalıştırma

1. `MERGE2048.xcodeproj` dosyasını Xcode ile aç (Xcode 16 veya üstü).
2. **Signing & Capabilities** sekmesinde kendi Team'ini seç ve gerekiyorsa
   Bundle Identifier'ı değiştir (varsayılan: `com.merge2048.app`).
3. `MERGE2048` şemasını seç, bir iPhone simülatörü seç ve **Run** (⌘R).
4. Tüm testler için **Test** (⌘U). Şema paket testlerini ve UI testlerini birlikte çalıştırır.

Proje dosyası açılmazsa yedek yol: `brew install xcodegen && xcodegen generate`.

Komut satırından yalnızca oyun motoru testleri (Mac veya Linux):

```
cd Packages/MergeKit && swift test
```

## Klasör yapısı

```
App/                  Uygulama kabuğu: giriş noktası, servisler, Aşama 1 giriş ekranı, varlıklar, TR/EN metinler
Config/Info.plist     Launch screen ve şifreleme beyanı (geri kalanı build ayarlarından üretilir)
Packages/MergeKit/    Bütün oyun ve özellik kodu
  Sources/MergeCore        GameID, GameEvent, GameEngine, SeededRandom, GameSummary
  Sources/ClassicEngine    Saf Swift Classic 2048 motoru (UI yok)
  Sources/ConnectEngine    Saf Swift Connect 2248 motoru (UI yok)
  Sources/Persistence      SnapshotStore (JSON, mod başına dosya), RecordStore (SwiftData)
  Sources/DesignSystem     Renkler, tipografi, taş renkleri, LayoutMetrics, bileşenler
  Sources/GameShell        Ortak oyun iskeleti: üst çubuk, duraklat/sonuç kartları, SessionCoordinator
  Sources/ClassicFeature   Classic ekranı ve ViewModel
  Sources/ConnectFeature   Connect ekranı, sürükleme ve ViewModel
  Tests/                   Her hedefin testleri
MERGE2048UITests/     Uçtan uca duman testleri
```

## Aşama durumu

Linux'ta çalışan testler: 85 motor, çekirdek ve kayıt testi + 35 ViewModel ve dokunma testi (toplam 120). Her push'ta GitHub Actions bunları macOS'ta ve uygulamayı iOS Simulator'da UI testleriyle birlikte çalıştırır.

| Aşama | Durum |
| --- | --- |
| 1 – Altyapı + Classic 2048 | Tamam; iOS Simulator'da derlendi, UI testi geçti |
| 2 – Connect 2248 | Tamam; iOS Simulator'da derlendi, UI testi geçti |
| 3 – Drop Mode | Kod tamam (saf Swift fizik motoru), Linux'ta testler geçti |
| 4 – Ana uygulama entegrasyonu | Başlamadı |
| 5 – Son düzenlemeler | Başlamadı |
