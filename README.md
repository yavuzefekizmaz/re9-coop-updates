# RE9 Ortak Oyun — Özel GitHub Güncelleyici ve Otomatik Raporlayıcı Kurulumu

Bu kurulum **yalnızca sizin ve arkadaş grubunuzun** özel kullanımı içindir.

## 1. Tek Tıkla Güncelleyici (`RE9_Guncelle.bat`)
1. GitHub'da **özel (Private)** veya gizli bir depo oluşturun (ör. `kullanici/re9-coop-updates`).
2. `outputs\RE9_Custom_r6_0_Kurulum\package.json` dosyasındaki `files` listesini ve güncellenen dosyaları (`payload\...`) bu depoya yükleyin; `manifest.json` içine her dosyanın `path`, `url` (depo içi göreli yol) ve `sha256` özetini yazın.
3. `outputs\RE9_Guncelle.bat` dosyasında `KULLANICI/REPO` yazan yeri kendi depo adresinizle değiştirin.
4. Arkadaşlarınıza **yalnızca bu tek `RE9_Guncelle.bat` dosyasını** bir kez gönderin; masaüstüne koysunlar. Gelecek güncellemelerde sadece GitHub'daki `manifest.json` ve değişen dosyayı güncellemeniz yeterlidir.

## 2. Otomatik Hata ve Çıkış Raporlayıcısı (`RE9_Rapor_Gonderici`)
1. GitHub → Settings → Developer settings → Fine-grained tokens üzerinden yalnızca bu depo için **Issues: Read & Write** yetkili bir token oluşturun.
2. Oyun klasöründeki `reframework\data\re9coop_github.json` dosyasını şu biçimde oluşturun:
   ```json
   {
     "repo": "KULLANICI/REPO",
     "token": "github_pat_..."
   }
   ```
3. Oyunu açmadan önce `outputs\RE9_Rapor_Gonderici\RE9_Rapor_Gonderici_Baslat.bat` dosyasını çalıştırın:
   - Oyun içinde **`F5`** tuşuna basıldığında `re9coop_f5_report.json` otomatik olarak GitHub Issue olarak açılır.
   - Oyun kapandığında `re9coop_stability_report.json` ve `re2_framework_log.txt` özeti (genel IP adresleri maskelenerek) otomatik olarak GitHub Issue olarak gönderilir.
