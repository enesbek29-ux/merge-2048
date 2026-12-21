# MERGE 2048: App Store hazırlığı

## Kimlik
| Alan | Değer |
| --- | --- |
| Uygulama adı | MERGE 2048 |
| Bundle ID | `com.enesbekci.merge2048` (Apple Developer hesabında kendi alan adınla değiştir, ör. `com.enesbekci.merge2048`) |
| Kategori | Oyunlar → Bulmaca (ikincil: Oyunlar → Masa Oyunu) |
| Yaş sınırı | 4+ (şiddet, reklam, satın alma, kullanıcı içeriği yok) |
| Fiyat | Ücretsiz veya tek seferlik ücret (uygulama içi satın alma yok) |
| Desteklenen cihazlar | iPhone ve iPad, iOS 17 ve üzeri |
| Diller | English, Türkçe |

## Gizlilik ("App Privacy" formu)
- **Data Not Collected / Veri Toplanmıyor.** Uygulama ağ bağlantısı kurmaz, reklam, analiz, takip ve hesap yoktur.
- `PrivacyInfo.xcprivacy` uygulamada var: takip yok, toplanan veri yok, yalnızca UserDefaults (CA92.1, uygulamanın kendi ayarları).
- Şifreleme: `ITSAppUsesNonExemptEncryption = NO` (Info.plist'te).
- Gizlilik politikası URL'si zorunlu: kısa bir sayfa yeterli (metin aşağıda).

## English

**Subtitle (30):** Classic, Connect & Drop merge

**Promotional text (170):** Three ways to merge, one goal: reach 2048. Swipe in Classic, draw chains in Connect, and stack falling blocks in Drop Mode. Offline, no ads.

**Description:**
MERGE 2048 brings three number-merging puzzles together in one clean, dark, distraction-free app.

• CLASSIC 2048: Swipe to slide every tile. Matching numbers merge. Plan ahead and reach 2048.
• CONNECT 2248: Draw a path across matching neighbours in any of eight directions. Longer chains, bigger bonuses.
• DROP MODE: Aim, drop and watch blocks roll into place. Matching blocks merge on contact and can trigger chain reactions. Keep the stack below the line.

Also inside:
• Statistics for every mode, with your recent games on a chart
• Achievements, from First Merge to Drop Legend
• A daily goal and streak to keep you coming back
• One-step undo, automatic save, pick up right where you left off
• Sound effects and haptics, both optional
• VoiceOver, Dynamic Type and Reduce Motion support
• Built for iPhone and iPad

No ads. No accounts. No tracking. Works completely offline. Your progress never leaves your device.

**Keywords (100):** 2048,merge,puzzle,number,drop,connect,2248,brain,logic,tiles,offline,blocks,chain,math

**What's New:** First release.

## Türkçe

**Alt başlık (30):** 3 modlu sayı birleştirme

**Tanıtım metni (170):** Birleştirmenin üç yolu, tek hedef: 2048. Classic'te kaydır, Connect'te zincir çiz, Drop Modu'nda düşen blokları diz. Çevrimdışı, reklamsız.

**Açıklama:**
MERGE 2048, üç sayı birleştirme bulmacasını sade, koyu ve dikkat dağıtmayan tek bir uygulamada buluşturur.

• CLASSIC 2048: Kaydır, tüm taşlar kaysın. Aynı sayılar birleşir. Önceden düşün ve 2048'e ulaş.
• CONNECT 2248: Aynı sayıdaki komşu taşları sekiz yönde birbirine bağla. Zincir uzadıkça bonus büyür.
• DROP MODU: Nişan al, bırak, blokların yerine yuvarlanışını izle. Aynı bloklar değince birleşir ve zincirleme birleşmeler başlatabilir. Yığını çizginin altında tut.

Ayrıca:
• Her mod için istatistikler ve son oyunların grafiği
• İlk Birleşme'den Drop Efsanesi'ne başarımlar
• Günlük hedef ve seri
• Tek adım geri alma, otomatik kayıt, kaldığın yerden devam
• İsteğe bağlı ses efektleri ve titreşim
• VoiceOver, Dinamik Yazı ve Hareketi Azalt desteği
• iPhone ve iPad için tasarlandı

Reklam yok. Hesap yok. Takip yok. Tamamen çevrimdışı çalışır. İlerlemen cihazından hiç çıkmaz.

**Anahtar kelimeler (100):** 2048,birleştir,bulmaca,sayı,zeka,mantık,blok,zincir,connect,drop,2248,çevrimdışı,oyun

**Yenilikler:** İlk sürüm.

## Gizlilik politikası metni (web sayfasına koymak için)
MERGE 2048 kendi sunucusu olmayan, hesap istemeyen bir oyundur; reklam, analiz ve takip araçları içermez. Oyun kayıtları, istatistikler ve ayarlar yalnızca cihazınızda tutulur ve uygulama silindiğinde kaldırılır. Game Center'a giriş yaptıysanız, her moddaki en iyi skorunuz sıralamalarda görünmesi için Apple Game Center'a gönderilir; bunu uygulama ayarlarından kapatabilirsiniz. Game Center verileri Apple'ın gizlilik politikasına tabidir.

## Yayın öncesi yapılacaklar (Apple hesabı gerekir)
1. Apple Developer Program üyeliği (yıllık 99 USD).
2. Xcode'da Signing & Capabilities → Team seç, bundle ID'yi değiştir.
3. App Store Connect'te uygulama kaydı, yukarıdaki metinler ve gizlilik formu.
4. Ekran görüntüleri: 6.9" iPhone ve 13" iPad (Simulator'dan alınabilir).
5. Product → Archive → Distribute → TestFlight, sonra incelemeye gönder.
