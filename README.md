# Piyasa

Kripto ve emtia için destek, direnç ve alarm takibi. [Web sürümünün](https://actuntas.github.io/finance/) SwiftUI ile yazılmış iOS uygulaması.

- Binance'ten canlı fiyat (WebSocket) ve 5 dakikada bir mum, vadeli ve emir defteri verisi
- Salınım, pivot, SMA, Fibonacci ve 52 hafta seviyelerinin birleştiği destek ve dirençler
- Seviyeye yaklaşma, kırılım, sert hareket, fonlama dönüşü, RSI ve büyük emir alarmları
- Varlık bazında alarm açıp kapatma
- iOS 26 Liquid Glass arayüzü, açık ve koyu tema

## Derleme

Xcode 26 veya üstü, iOS 26 hedefi. Proje [XcodeGen](https://github.com/yonaskolb/XcodeGen) ile üretilir:

```sh
xcodegen generate
open Piyasa.xcodeproj
```

## Yapı

- `App/`: giriş noktası ve `AppContainer` (uzun ömürlü nesneler burada kurulup environment ile verilir)
- `Core/`: Binance istemcisi, canlı akış, analiz motoru, alarm motoru
- `Domain/`: modeller
- `DesignSystem/`: renkler, kartlar, grafikler
- `Features/`: Piyasa ve Alarmlar ekranları

Veriler Binance'ten alınır. Yatırım tavsiyesi değildir.
