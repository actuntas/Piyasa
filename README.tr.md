# Piyasa

Kripto ve emtia için destek, direnç ve alarm takibi. [Web sürümünün](https://actuntas.github.io/finance/) SwiftUI ile yazılmış iOS 26 uygulaması.

[English](README.md)

<p>
  <img src="docs/screenshots/market-light.png" width="200" alt="Piyasa ekranı, açık tema">
  <img src="docs/screenshots/market-dark.png" width="200" alt="Piyasa ekranı, koyu tema">
  <img src="docs/screenshots/alerts-light.png" width="200" alt="Alarmlar ekranı, açık tema">
  <img src="docs/screenshots/alerts-dark.png" width="200" alt="Alarmlar ekranı, koyu tema">
</p>

## Özellikler

- Binance'ten WebSocket ile canlı fiyat; mum, vadeli ve emir defteri verisi arka planda yenilenir
- Salınım, günlük ve haftalık pivot, hareketli ortalama, Fibonacci ve 52 hafta seviyelerinin birleştiği destek ve dirençler
- Seviyeler ve SMA 20/50 ile mum grafiği, basılı tutup kaydırınca değerler, 4 saatlik ve günlük görünüm
- Seviyeye yaklaşma, kırılım, sert hareket, fonlama dönüşü, RSI ve büyük emir alarmları; varlık bazında açılıp kapanır, tekrar etmemesi için bekleme süresi vardır
- Ana ekran, kilit ekranı ve CarPlay için takip listesi widget'ı
- Beş dil: İngilizce, Türkçe, İspanyolca, Rusça ve Ukraynaca
- iOS 26 Liquid Glass arayüzü, açık ve koyu tema

## Derleme

Xcode 26 ve iOS 26 gerekir. Xcode projesi repoda olduğu için `Piyasa.xcodeproj` doğrudan açılabilir. Proje `project.yml` dosyasından [XcodeGen](https://github.com/yonaskolb/XcodeGen) ile üretilir; `project.yml` değişince:

```sh
xcodegen generate
```

## Testler

Alarm kuralları, göstergeler, seviye analizi, emir duvarları ve hata sınıflandırması Swift Testing ile test edilir.

```sh
xcodebuild test -project Piyasa.xcodeproj -scheme Piyasa \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## Sınırlar

- Alarmlar yalnızca uygulama açıkken çalışır.
- Binance'in bağlantıya izin vermediği bölgelerde (ör. ABD) veri yerine bilgilendirme mesajı gösterilir.

Mimari ve tasarım kararları için [İngilizce README](README.md)'ye bakın.

Veriler Binance'ten canlı alınır. Piyasa'nın Binance ile bir bağlantısı yoktur ve yatırım tavsiyesi değildir.
