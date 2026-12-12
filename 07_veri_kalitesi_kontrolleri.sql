/* 07_veri_kalitesi_kontrolleri.sql
   Yükleme ve dönüşüm sonrası doğrulama sorguları */

USE IstanbulSuDB;
GO

-- 1) Satır sayısı mutabakatı: staging x baraj sayısı = fact
SELECT 'Doluluk' AS Veri,
       (SELECT COUNT(*) FROM stg.BarajDoluluk) * 10 AS Beklenen,
       (SELECT COUNT(*) FROM fact.GunlukDoluluk)     AS Gerceklesen
UNION ALL
SELECT 'Yağış',
       (SELECT COUNT(*) FROM stg.YagisVeVerilenSu) * 10,
       (SELECT COUNT(*) FROM fact.GunlukYagis)
UNION ALL
SELECT 'Günlük verilen su',
       (SELECT COUNT(*) FROM stg.YagisVeVerilenSu),
       (SELECT COUNT(*) FROM fact.GunlukVerilenSu)
UNION ALL
SELECT 'İlçe yıllık tüketim (39 ilçe x 9 yıl)',
       39 * 9,
       (SELECT COUNT(*) FROM fact.IlceYillikTuketim);

-- 2) Eşleşmeyen ilçe adları (beklenen: 0 satır)
SELECT DISTINCT TRIM(Ilce) AS KaynakAd, 'IlceTuketim_2015_2022' AS Kaynak
FROM stg.IlceTuketim_2015_2022
WHERE TRIM(Ilce) NOT IN (SELECT KaynakAd FROM dim.IlceAdEslestirme)
UNION
SELECT DISTINCT TRIM(Ilce), 'IlceTuketim_2023'
FROM stg.IlceTuketim_2023
WHERE Ilce IS NOT NULL AND TRIM(Ilce) <> N'GENEL TOPLAM'
  AND TRIM(Ilce) NOT IN (SELECT KaynakAd FROM dim.IlceAdEslestirme)
UNION
SELECT DISTINCT TRIM(Ilce), 'IlceTuketim_2000_2015'
FROM stg.IlceTuketim_2000_2015
WHERE TRIM(Ilce) NOT IN (SELECT KaynakAd FROM dim.IlceAdEslestirme);

-- 3) Tarih sürekliliği: doluluk serisinde eksik gün (beklenen: 0)
SELECT COUNT(*) AS EksikGunSayisi
FROM dim.Tarih t
WHERE t.Tarih BETWEEN (SELECT MIN(Tarih) FROM fact.GunlukDoluluk)
                  AND (SELECT MAX(Tarih) FROM fact.GunlukDoluluk)
  AND NOT EXISTS (SELECT 1 FROM fact.GunlukDoluluk d WHERE d.Tarih = t.Tarih);

-- 4) Değer aralığı: doluluk 0-1 dışında (beklenen: 0)
SELECT COUNT(*) AS AralikDisiKayit
FROM fact.GunlukDoluluk
WHERE DolulukOrani < 0 OR DolulukOrani > 1;

-- 5) Uygulanan düzeltmelerin özeti
SELECT 'GunlukDoluluk' AS Tablo, DuzeltmeTipi, COUNT(*) AS KayitSayisi,
       MIN(Tarih) AS IlkTarih, MAX(Tarih) AS SonTarih
FROM fact.GunlukDoluluk
WHERE DuzeltmeTipi IS NOT NULL
GROUP BY DuzeltmeTipi
UNION ALL
SELECT 'AylikVerilenSu', DuzeltmeTipi, COUNT(*), MIN(AyBaslangic), MAX(AyBaslangic)
FROM fact.AylikVerilenSu
WHERE DuzeltmeTipi IS NOT NULL
GROUP BY DuzeltmeTipi
UNION ALL
SELECT 'IlceYillikTuketim', Kaynak, COUNT(*), DATEFROMPARTS(MIN(Yil), 1, 1), DATEFROMPARTS(MAX(Yil), 1, 1)
FROM fact.IlceYillikTuketim
WHERE Kaynak LIKE N'2015 aykırı%'
GROUP BY Kaynak;

-- 6) Genel doluluk doğrulaması: İSKİ'nin 21.11.2023 için açıkladığı oran %23,08
SELECT Tarih, CAST(GenelDolulukOrani * 100 AS DECIMAL(5,2)) AS GenelDolulukYuzde
FROM rpt.vw_GunlukGenelDoluluk
WHERE Tarih = '2023-11-21';

-- 7) 2023 ilçe toplamı ile kaynaktaki GENEL TOPLAM satırı
SELECT
    (SELECT SUM(TuketimM3) FROM fact.IlceYillikTuketim WHERE Yil = 2023) AS IlceToplami,
    (SELECT TRY_CONVERT(BIGINT, Aciklama)
     FROM stg.IlceTuketim_2023 WHERE TRIM(Ilce) = N'GENEL TOPLAM') AS KaynaktakiGenelToplam;

-- 8) 2015 yılının iki kaynaktaki değerleri (yöntem farkı)
SELECT
    e.IlceID,
    i.IlceAdi,
    TRY_CONVERT(BIGINT, a.Y2015) AS EskiKaynak2015,
    TRY_CONVERT(BIGINT, b.Y2015) AS YeniKaynak2015,
    CAST(100.0 * (TRY_CONVERT(BIGINT, b.Y2015) - TRY_CONVERT(BIGINT, a.Y2015))
         / TRY_CONVERT(BIGINT, a.Y2015) AS DECIMAL(6,1)) AS FarkYuzde
FROM stg.IlceTuketim_2000_2015 a
JOIN dim.IlceAdEslestirme e ON e.KaynakAd = TRIM(a.Ilce)
JOIN dim.Ilce i ON i.IlceID = e.IlceID
JOIN dim.IlceAdEslestirme e2 ON e2.IlceID = e.IlceID
JOIN stg.IlceTuketim_2015_2022 b ON TRIM(b.Ilce) = e2.KaynakAd
ORDER BY FarkYuzde;

-- 9) Yıllık verilen su: aylık kaynak ile günlük kaynağın toplamı
SELECT
    a.Yil,
    a.AylikToplam,
    g.GunlukToplam,
    CAST(100.0 * (a.AylikToplam - g.GunlukToplam) / g.GunlukToplam AS DECIMAL(6,2)) AS FarkYuzde
FROM (SELECT Yil, SUM(VerilenSuM3) AS AylikToplam FROM fact.AylikVerilenSu GROUP BY Yil HAVING COUNT(*) = 12) a
JOIN (SELECT YEAR(Tarih) AS Yil, SUM(CAST(VerilenSuM3 AS BIGINT)) AS GunlukToplam
      FROM fact.GunlukVerilenSu GROUP BY YEAR(Tarih) HAVING COUNT(*) >= 365) g
  ON g.Yil = a.Yil
ORDER BY a.Yil;
GO
