# MJ Radio — Backup & Recovery

Bu belge, `mj_radio` projesini GitHub ve özel dosya yedeği kullanarak manuel olarak yedeklemek ve gerektiğinde yeni bir Linux sisteminde geri yüklemek için hazırlanmıştır.

## 1. Yedekleme sistemi

Bu proje iki parçalı yedeklenir:

### GitHub yedeği

GitHub'daki private repository:

`https://github.com/ozgurer34/mj_radio`

Burada kaynak kodu ve proje dosyaları bulunur.

GitHub'a gönderilmeyen dosyalar:

- `build/`
- `.dart_tool/`
- Flutter tarafından yeniden oluşturulabilen diğer build/cache dosyaları
- `android/key.properties`
- `android/app/keystore/`

### Özel dosya yedeği

GitHub dışında ayrıca saklanan dosya:

`~/mj_radio_private_backup.zip`

Bu ZIP içinde:

- `android/key.properties`
- `android/app/keystore/`

bulunur.

Bu ZIP GitHub'a yüklenmemelidir. Harici HDD veya güvenilir, tercihen şifreli bir bulut yedeğinde saklanmalıdır.

---

## 2. Normal manuel yedekleme

Proje klasörüne gir:

```bash
cd ~/Projects/flutter_projects/mj_radio
```

Değişiklikleri kontrol et:

```bash
git status
```

Değişiklikler doğruysa:

```bash
git add .
git commit -m "Yedekleme"
git push
```

Özel dosya ZIP'ini yeniden oluştur:

```bash
cd ~/Projects/flutter_projects/mj_radio

rm -f ~/mj_radio_private_backup.zip

zip -r ~/mj_radio_private_backup.zip \
    android/key.properties \
    android/app/keystore/
```

ZIP'i kontrol et:

```bash
ls -lh ~/mj_radio_private_backup.zip
```

`build/` ve `.dart_tool/` klasörlerini yedeklemeye gerek yoktur. Gerektiğinde Flutter tarafından yeniden oluşturulurlar.

---

## 3. Yeni Linux kurulumu sonrası

Yeni sistemde önce Git ve GitHub CLI kurulmalıdır:

```bash
sudo apt install git gh
```

Flutter SDK'yı kurduktan sonra kontrol et:

```bash
flutter --version
```

GitHub hesabına giriş yap:

```bash
gh auth login
```

Projeler klasörünü oluştur:

```bash
mkdir -p ~/Projects/flutter_projects
cd ~/Projects/flutter_projects
```

GitHub'dan projeyi indir:

```bash
git clone https://github.com/ozgurer34/mj_radio.git
```

Projeye gir:

```bash
cd ~/Projects/flutter_projects/mj_radio
```

---

## 4. Flutter bağımlılıklarını geri oluşturma

```bash
flutter pub get
```

Flutter kurulumunu kontrol et:

```bash
flutter doctor
```

---

## 5. Özel dosyaları geri yükleme

Özel ZIP yedeğini harici HDD veya buluttan yeni sisteme kopyala.

ZIP Home klasöründeyse:

```bash
cd ~/Projects/flutter_projects/mj_radio
```

İçeriğini kontrol et:

```bash
unzip -l ~/mj_radio_private_backup.zip
```

Geri yükle:

```bash
unzip -o ~/mj_radio_private_backup.zip
```

Kontrol et:

```bash
ls -l android/key.properties
ls -ld android/app/keystore
```

---

## 6. Projeyi çalıştırma

Cihazları kontrol et:

```bash
flutter devices
```

Projeyi çalıştır:

```bash
flutter run
```

---

## 7. Sonraki manuel GitHub yedeklemeleri

Projede değişiklik yaptıktan sonra:

```bash
cd ~/Projects/flutter_projects/mj_radio

git status
git add .
git commit -m "Yedekleme"
git push
```

---

## 8. Özel ZIP yedeğini güncelleme

`key.properties` veya keystore değişirse ZIP'i yeniden oluştur:

```bash
cd ~/Projects/flutter_projects/mj_radio

rm -f ~/mj_radio_private_backup.zip

zip -r ~/mj_radio_private_backup.zip \
    android/key.properties \
    android/app/keystore/
```

Daha sonra ZIP'i harici HDD veya güvenilir bulut yedeğine tekrar kopyala.

---

## 9. Yedekleme kontrol listesi

- [ ] GitHub repository güncel
- [ ] GitHub repository private
- [ ] `android/key.properties` GitHub'da bulunmuyor
- [ ] `android/app/keystore/` GitHub'da bulunmuyor
- [ ] `mj_radio_private_backup.zip` ayrı bir yerde mevcut
- [ ] Özel ZIP'in güncel bir kopyası var
- [ ] GitHub hesabına erişim sağlanabiliyor

---

## 10. Yeni sistemde hızlı kurtarma

Temel kurtarma sırası:

```bash
sudo apt install git gh
gh auth login

mkdir -p ~/Projects/flutter_projects
cd ~/Projects/flutter_projects

git clone https://github.com/ozgurer34/mj_radio.git
cd mj_radio

flutter pub get

unzip -o ~/mj_radio_private_backup.zip

flutter doctor
flutter devices
flutter run
```

Bu işlemler sonunda:

- kaynak kodu GitHub'dan,
- özel Android imzalama dosyaları ayrı ZIP yedeğinden,
- Flutter'ın yeniden oluşturulabilir dosyaları ise `flutter pub get` ve build işlemlerinden

geri kazanılmış olur.

---

## 11. Yedekleme sistemi

GitHub kaynak kodunun ana yedeğidir.

Özel ZIP, GitHub'da tutulmayan ve yeniden oluşturulması zor veya gerekli özel dosyaların yedeğidir.

`build/` ve `.dart_tool/` gibi yeniden oluşturulabilen dosyalar yedeklenmez.

İleride bu manuel işlemler güvenli şekilde otomatikleştirilebilir.