# DevDock — AGENTS.md

## Proje
DevDock, yerel geliştirme projelerinin başlatma kurallarını, portlarını, süreç durumlarını ve gömülü terminal çıktılarını tek bir macOS uygulamasında yönetir.
- Derleme: `swift build`
- Test: `swift test`
- Çalıştırma: `swift run DevDock`

## Değişmez Kurallar
- `git push`, `git merge` ve `gh pr merge` yapılmaz; yayın Doğukan'dadır.
- Kritik/geri dönüşü zor silme ve üzerine yazma işlemlerinde Doğukan'a sorulur.
- Kişisel veri, gizli anahtar ve `.env` içeriği repoya girmez.
- Swift 6 sıkı eşzamanlılık kurallarına uyulur; arayüzde gradyan kullanılmaz.

## Belgeleri Güncel Tut
- Kod veya mimari değiştiğinde `README.md`, `README.tr.md`, `docs/ARCHITECTURE.md`, `docs/ARCHITECTURE.tr.md` ve `CHANGELOG.md` aynı işte birlikte güncellenir.

## Bitirmeden Önce
- `swift build` ve `swift test` hatasız geçer.
- Dokunulmayan veya yarım kalan yerler son mesajda açıkça belirtilir.
