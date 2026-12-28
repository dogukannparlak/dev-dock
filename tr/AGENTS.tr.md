[English](../AGENTS.md) · **Türkçe**

# DevDock

## Amaç

DevDock, yerel geliştirme projelerinin çalıştırma kurallarını tek yerden tanımlamak, servisleri varsayılan ya da özel portta başlatmak, açık/kapalı port ve süreç durumunu izlemek ve `Terminal.app` açmadan gömülü terminal çıktılarını takip etmek için planlanan yerel macOS uygulamasıdır (ana pencere + menü çubuğu). Bkz. [README.tr.md](../README.tr.md), [tr/future.tr.md](future.tr.md), [docs/ARCHITECTURE.tr.md](../docs/ARCHITECTURE.tr.md) ve [CHANGELOG.md](../CHANGELOG.md).

## Depo düzeni

- `future.md` — Planlanan özellik kümesi (fikir ve planlama aşaması)
- `docs/` — Mimari ve teknik belgeler (`ARCHITECTURE.md`, `ARCHITECTURE.tr.md`)
- `tr/` — Türkçe eşler (`tr/future.tr.md`, `tr/AGENTS.tr.md`); kökte ayrıca `README.tr.md` bulunur
- `Sources/` — Asgari Swift 6 iskeleti (`DevDockCore/`, `DevDock/`)
- `Tests/` — Asgari Swift Testing hedefi (`DevDockCoreTests/`)
- `Package.swift`, `VERSION` — Swift Package tanımı ve tek sürüm kaynağı

## Proje aşaması ve komutlar

- **Mevcut aşama (Fikir ve planlama):** Doğukan açıkça "uygulayalım" demedikçe yeni uygulama kodu yazılmaz ve `Sources/`/`Tests/` genişletilmez; yalnız planlama ve dokümantasyon dosyaları güncellenir.
- Çalışma zamanı / araçlar: macOS 15+ (macOS 26+ üzerinde Liquid Glass), Swift 6 (`Package.swift`)
- Derleme: `swift build`
- Çalıştırma: `swift run DevDock`
- Test: `swift test`

## Proje skill’leri

- `~/.agents/skills/proje-baslat/SKILL.md` ve `~/.agents/skills/agents-md/SKILL.md` yönergeleri izlenir.
- Uygulama başladığında `~/.agents/skills/macos-uygulamasi/SKILL.md`, `~/.agents/skills/swiftui-pro/SKILL.md` ve `~/.agents/skills/write-swift/SKILL.md` yönergeleri izlenir.

## Çalışma kuralları

- Değişiklikler istenen kapsamda ve cerrahi tutulur; gereksiz soyutlama yapılmaz, yeni bağımlılık gerekçelendirilir.
- Tamamlandı demeden önce gerçek derleme, test, lint ve yerel bağlantı doğrulaması yapılır; doğrulanamayanlar açıkça bildirilir.
- İlgili belgeler (`README`, `future.md`, `docs/`, `CHANGELOG`) ve iki dilli eşleri aynı değişiklikte güncellenir; yapısal değişikliklerden sonra `agents-md` çalıştırılır.
- Kodda İngilizce tanımlayıcılar ve gerektiğinde Türkçe yorumlar kullanılır. Doğukan ile iletişim Türkçedir; "sen/ben" kullanılmaz ("Doğukan" ve ajanın adı kullanılır), varsayımlar sorgulanır ve emin olunmayan yerde bu açıkça belirtilir.
- Swift 6 sıkı eşzamanlılık kurallarına uyulur; arayüzde ve simgelerde gradyan kullanılmaz.
- Gizli anahtarlar, tokenlar, `.env` içerikleri ve kişisel veriler Git’e eklenmez.

## Bilinen tuzaklar / Dokunulmayacak alanlar

- `.build/`, `.swiftpm/`, `DerivedData/` — Otomatik üretilen derleme çıktıları; elle düzenlenmez ve Git’e eklenmez.
- `Sources/` ve `Tests/` — Doğukan planlamadan uygulamaya geçişi açıkça onaylayana kadar dondurulmuştur.

## Git ve dosya değişiklikleri

- Conventional Commits biçimi kullanılır (`feat:`, `fix:`, `docs:`, `refactor:`, `chore:`).
- `git push` veya `git merge` öncesinde Doğukan’dan açık izin alınır.
- Geri dönüşü zor dosya silme veya üzerine yazma işlemlerinden önce Doğukan’a sorulur.
