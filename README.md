# İstanbul Baraj Doluluk ve Su Analizi

İstanbul'un 10 içme suyu barajına ait 23 yıllık günlük doluluk verisini; barajlara düşen yağış, şehre verilen su ve ilçe bazlı tüketim verileriyle birleştiren uçtan uca bir veri analitiği projesi.

**Araçlar:** SQL Server 2022 (T-SQL) · Power BI Desktop (DAX, TMDL/PBIR proje formatı)
**Veri kaynağı:** [İBB Açık Veri Portalı](https://data.ibb.gov.tr) – İSKİ veri setleri

![Genel Bakış](images/01_genel_bakis.jpg)

---

## İçindekiler
- [İş Soruları](#iş-soruları)
- [Veri Setleri](#veri-setleri)
- [Mimari ve Veri Modeli](#mimari-ve-veri-modeli)
- [Veri Temizleme](#veri-temizleme)
- [Doğrulama](#doğrulama)
- [Temel Bulgular](#temel-bulgular)
- [Power BI Raporu](#power-bi-raporu)
- [Klasör Yapısı](#klasör-yapısı)
- [Çalıştırma](#çalıştırma)
- [Sınırlılıklar](#sınırlılıklar)

---

## İş Soruları

1. İstanbul'un baraj doluluğu yıllar içinde nasıl değişti, en kurak dönemler hangileri?
2. Doluluk hangi aylarda artıyor, hangi aylarda azalıyor?
3. Hangi barajlar daha istikrarlı, hangileri daha kırılgan? Avrupa ve Anadolu yakası arasında fark var mı?
4. Yağış ile doluluk değişimi arasındaki ilişki ne kadar güçlü?
5. Mevcut rezerv, yeni su girişi olmadan kaç gün yeter?
6. Şehrin su talebi nasıl büyüyor, hangi ilçeler en çok tüketiyor ve en hızlı büyüyor?
7. Şehre verilen su ile ilçelerde tahakkuk eden tüketim arasındaki fark nasıl seyrediyor?

## Veri Setleri

| Veri seti (İSKİ) | Dönem | Detay |
|---|---|---|
| İstanbul Barajları Günlük Doluluk Oranları | 23.10.2000 – 19.02.2024 | 10 baraj, günlük |
| İstanbul Barajlarında Yağış ve Günlük Tüketim Verileri | 01.01.2011 – 18.02.2024 | 10 baraj yağışı (mm) + şehre verilen günlük su (m³) |
| İstanbul'a Verilen Temiz Su Miktarları | 2009 – Ocak 2024 | aylık |
| İlçe Bazında Su Tüketim Miktarı (3 dosya) | 2000 – 2023 | 2000–2022 yıllık, 2023 aylık |

Ham dosyaların CSV kopyaları `data/raw/` klasöründedir.

## Mimari ve Veri Modeli

```
Ham CSV/Excel ──► stg (ham, metin) ──► dim / fact (temiz, tipli) ──► rpt (view) ──► Power BI
```

| Şema | İçerik |
|---|---|
| `stg` | Kaynak dosyaların değiştirilmeden yüklendiği tablolar (tüm alanlar NVARCHAR) |
| `dim` | `Baraj`, `Ilce`, `IlceAdEslestirme`, `Tarih` (2000–2024, hidrolojik yıl dahil) |
| `fact` | `GunlukDoluluk`, `GunlukYagis`, `GunlukVerilenSu`, `AylikVerilenSu`, `IlceYillikTuketim` |
| `rpt` | Power BI'ın bağlandığı raporlama view'ları |

```mermaid
erDiagram
    Tarih ||--o{ GunlukDoluluk : Tarih
    Tarih ||--o{ GunlukYagis : Tarih
    Tarih ||--o{ VerilenSu : Tarih
    Baraj ||--o{ GunlukDoluluk : BarajID
    Baraj ||--o{ GunlukYagis : BarajID
    Ilce  ||--o{ IlceTuketimi : IlceID
    Baraj {
        int BarajID PK
        string BarajAdi
        string Yaka
        decimal KapasiteMilyonM3
    }
    Ilce {
        int IlceID PK
        string IlceAdi
        string Yaka
    }
    GunlukDoluluk {
        date Tarih FK
        int BarajID FK
        decimal DolulukOrani
        decimal SuHacmiM3
    }
```

**Genel doluluk**, İSKİ'nin yöntemine uygun olarak barajların azami biriktirme hacmine göre ağırlıklandırılır (toplam 868,683 milyon m³):

```
Genel Doluluk = Σ (baraj doluluk oranı × baraj kapasitesi) / Σ baraj kapasitesi
```

## Veri Temizleme

Tüm dönüşümler `sql/05_donusum_ve_temizleme.sql` içinde, kural tabanlı ve tekrarlanabilir şekilde yapılır. Düzeltilen kayıtlar `DuzeltmeTipi` (ilçe tablosunda `Kaynak`) alanıyla işaretlenir.

| Sorun | Etkilenen kayıt | Çözüm |
|---|---|---|
| 01.04–08.08.2023 arası satırlarda tarih metin (`1.4.2023`), oran yüzde (`60.65`) olarak girilmiş | 130 gün × 10 baraj | Tarih `PARSENAME` ile çözümlendi, değer /100 |
| Alibey Barajı 2000–2008 arası `0` değerleri (ölçüm yok) | 210 | `NULL` |
| Tek günlük sıçramalar (ör. 25.12.2007'de Kazandere %1,5 → %88 → %1,6) | 11 | `LAG`/`LEAD` ile tespit, komşu günlerin ortalaması |
| Temiz su verisinde birim değişimi (2009–2019 bin m³, 2020+ m³) | 131 ay | ×1000 |
| Aralık 2019 temiz su değeri (51.278 bin m³, diğer aylar ~85.000) | 1 | Günlük verilerin toplamı (87,5 milyon m³) |
| İlçe adlarında yazım farkları (`SALTANGAZİ`, `GOP`, `B.ÇEKMECE`…) ve İstanbul dışı satırlar (Kocaeli, Gebze) | – | `dim.IlceAdEslestirme` eşleştirme tablosu |
| 2023 ilçe dosyasında `GENEL TOPLAM` satırı, aylık yapı | – | Toplam satırı hariç, 12 ay toplamı |
| Güngören 2015 değeri (18,99 milyon m³; 2016: 12,60) | 1 | Eski kaynaktaki tutarlı değer (13,05) |
| 2000–2014 ilçe verisi farklı ölçüm yöntemiyle (2015 değerleri iki kaynakta %1–25 farklı) | – | Analiz 2015–2023 ile sınırlandı; ham veri `stg`'de korunuyor |

## Doğrulama

`sql/07_veri_kalitesi_kontrolleri.sql` sonuçları (`sonuclar/07_veri_kalitesi_sonuclari.txt`):

- Staging ve fact satır sayıları birebir tutuyor (85.200 / 47.970 / 4.797 / 351)
- Doluluk serisinde eksik gün yok, 0–1 aralığı dışında değer yok, eşleşmeyen ilçe adı yok
- Hesaplanan genel doluluk **21.11.2023 için %23,08**; İSKİ'nin aynı gün açıkladığı oranla aynı
- 2023 ilçe toplamı (884.817.111 m³) kaynaktaki genel toplamla aynı
- Aylık ve günlük verilen su toplamları yıllık bazda %0,1'in altında farkla tutuyor

## Temel Bulgular

Sorgular: `sql/08_analiz_sorgulari.sql` · Çıktılar: `sonuclar/08_analiz_sonuclari.txt`

**Kuraklık dönemleri**
- En kurak yıllar (yıllık ortalama doluluk): **2014 (%29,6)**, 2008 (%30,9), 2023 (%35,4), 2007 (%35,7).
- Genel doluluğun %30'un altında kaldığı en uzun kesintisiz dönem **26.07.2007 – 17.02.2008 (207 gün)**; dip nokta 05.11.2007'de **%9,2**.
- Yeni su girişi olmadığı varsayımıyla rezervin en az yettiği ay sonları: 31.08.2014 (~50 gün) ve 31.10.2023 (~52 gün).

**Mevsimsellik**
- Doluluk ortalamada Nisan'da zirve yapıyor (%82,3), Kasım'da dibe iniyor (%47,1).
- Mayıs–Ağustos arasında, incelenen 23 yılın hiçbirinde aylık net artış görülmedi.
- Yaz aylarında şehre verilen günlük su, yıllık ortalamanın %6,9 üzerine çıkıyor.

**Barajlar ve yakalar**
- 2011–2023 döneminde en istikrarlı baraj Ömerli (std. sapma 21,9 puan). En oynak barajlar Pabuçdere (37,8) ve Kazandere (36,3); Pabuçdere bu dönemde 1.184 gün %10'un altında kaldı.
- 2020 sonrasında Avrupa yakası barajları belirgin şekilde geride: 2020'de Anadolu %75,9, Avrupa %34,5; 2023'te Anadolu %54,4, Avrupa %22,5.
- Aylık yağış ile aylık doluluk değişimi arasındaki korelasyon barajlara göre 0,53 ile 0,69 arasında; en güçlü ilişki Terkos'ta.

**Talep ve ilçeler**
- Şehre verilen su 2011'de 824 milyon m³ iken 2023'te 1.117 milyon m³'e çıktı (**+%35,6**).
- 2023'te en çok su tüketen ilçe **Esenyurt** (54,4 milyon m³, toplamın %6,1'i). İlk 10 ilçe toplam tüketimin %40'ını oluşturuyor; Avrupa yakasının payı yaklaşık %64.
- 2015–2023 arasında en hızlı büyüyen ilçeler **Arnavutköy** (+%161,5, yıllık bileşik %12,8) ve **Tuzla** (+%130,4).
- Şehre verilen su ile ilçelerde tahakkuk eden tüketim arasındaki fark **2015'te %36,5 iken 2023'te %20,8'e** geriledi.

## Power BI Raporu

Rapor üç sayfadan oluşur ve doğrudan `rpt` view'larına bağlanır (Import). Sunucu ve veritabanı adı `SqlSunucu` / `Veritabani` parametreleriyle yönetilir.

| Sayfa | İçerik |
|---|---|
| Genel Bakış | Son doluluk, barajdaki su, rezervin yeteceği gün, %30 altı gün sayısı, günlük doluluk trendi, yıllık ve aylık ortalamalar |
| Barajlar | Baraj sıralaması, yaka karşılaştırması, yıl × ay ısı haritası, yıllık yağış |
| Su Talebi ve İlçeler | Verilen–tahakkuk dengesi, aylık talep profili, ilçe sıralaması ve büyüme tablosu |

Öne çıkan DAX ölçüleri (`Ölçüler` tablosu, 30 ölçü):

```dax
Doluluk % =
DIVIDE ( SUM ( 'Günlük Doluluk'[SuHacmiM3] ), SUM ( 'Günlük Doluluk'[KapasiteM3] ) )

Rezervin Yeteceği Gün =
VAR _t = [Son Veri Tarihi]
VAR _hacim = CALCULATE ( SUM ( 'Günlük Doluluk'[SuHacmiM3] ), 'Tarih'[Tarih] = _t )
VAR _gunlukOrt = CALCULATE ( AVERAGE ( 'Verilen Su'[VerilenSuM3] ), DATESINPERIOD ( 'Tarih'[Tarih], _t, -30, DAY ) )
RETURN DIVIDE ( _hacim, _gunlukOrt )

Kritik Gün Sayısı =
COUNTROWS ( FILTER ( VALUES ( 'Tarih'[Tarih] ), VAR _d = [Doluluk %] RETURN NOT ISBLANK ( _d ) && _d < 0.30 ) )

Doluluk Rengi =
VAR _d = [Doluluk %]
RETURN SWITCH ( TRUE (), ISBLANK ( _d ), BLANK (), _d < 0.30, "#C0392B", _d < 0.50, "#E67E22", _d < 0.70, "#F1C40F", "#2E86C1" )
```

![Barajlar](images/02_barajlar.jpg)
![Su Talebi ve İlçeler](images/03_su_talebi_ve_ilceler.jpg)

## Klasör Yapısı

```
istanbul-su-analizi/
├── data/raw/                     Kaynak verilerin CSV kopyaları
├── sql/
│   ├── 01_veritabani_ve_semalar.sql
│   ├── 02_staging_tablolari.sql
│   ├── 03_staging_yukleme.sql
│   ├── 04_boyut_tablolari.sql
│   ├── 05_donusum_ve_temizleme.sql
│   ├── 06_raporlama_viewlari.sql
│   ├── 07_veri_kalitesi_kontrolleri.sql
│   └── 08_analiz_sorgulari.sql
├── sonuclar/                     Kalite kontrol ve analiz sorgularının çıktıları
├── powerbi/
│   ├── IstanbulSuAnalizi.pbix
│   ├── IstanbulSuAnalizi.pbip
│   ├── IstanbulSuAnalizi.SemanticModel/   (TMDL)
│   └── IstanbulSuAnalizi.Report/          (PBIR)
└── images/
```

## Çalıştırma

1. `sql/` klasöründeki scriptleri SQL Server Management Studio'da **01'den 08'e sırayla** çalıştırın. `03_staging_yukleme.sql` ham veriyi script içinden yükler; harici dosya yolu gerekmez.
2. `powerbi/IstanbulSuAnalizi.pbix` dosyasını açın. Farklı bir sunucu kullanıyorsanız *Verileri dönüştür → Parametreleri düzenle* bölümünden `SqlSunucu` değerini değiştirip yenileyin.

## Sınırlılıklar

- Kaynak veriler İBB Açık Veri Portalı'nda Şubat 2024'e kadar güncellenmiştir.
- "Verilen – tahakkuk eden" farkı yalnızca şebeke kayıplarını değil; faturalanmayan kullanımı, sayaç farklarını ve dönemsel tahakkuk kaymalarını da içerir. Bu nedenle doğrudan kayıp-kaçak oranı olarak yorumlanmamalıdır.
- "Rezervin yeteceği gün" göstergesi yağış ve yeni su girişi olmadığı varsayımıyla hesaplanan basit bir göstergedir.
- Baraj kapasiteleri İSKİ'nin 868,683 milyon m³ toplamlı azami biriktirme hacimleridir.
