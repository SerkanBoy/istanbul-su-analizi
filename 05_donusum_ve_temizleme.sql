/* 05_donusum_ve_temizleme.sql
   Staging -> fact dönüşümü ve veri temizliği

   fact.GunlukDoluluk     : baraj x gün doluluk oranı (0-1)
   fact.GunlukYagis       : baraj x gün yağış (mm)
   fact.GunlukVerilenSu   : şehre verilen günlük su (m³)
   fact.AylikVerilenSu    : şehre verilen aylık su (m³)
   fact.IlceYillikTuketim : ilçe x yıl su tüketimi (m³), 2015-2023 */

USE IstanbulSuDB;
GO

DROP TABLE IF EXISTS fact.GunlukDoluluk;
DROP TABLE IF EXISTS fact.GunlukYagis;
DROP TABLE IF EXISTS fact.GunlukVerilenSu;
DROP TABLE IF EXISTS fact.AylikVerilenSu;
DROP TABLE IF EXISTS fact.IlceYillikTuketim;
GO

/* =================================================================
   1) fact.GunlukDoluluk
   - 2023-04-01..2023-08-08 arası satırlarda tarih metin (gg.aa.yyyy) ve
     oran yüzde olarak girilmiş -> tarih çözümlenir, değer /100
   - Alibey 2009 öncesi 0 değerleri ölçüm yokluğu -> NULL
   - Tek günlük sıçramalar -> komşu günlerin ortalaması
   ================================================================= */
CREATE TABLE fact.GunlukDoluluk (
    Tarih         DATE          NOT NULL REFERENCES dim.Tarih(Tarih),
    BarajID       TINYINT       NOT NULL REFERENCES dim.Baraj(BarajID),
    DolulukOrani  DECIMAL(9,6)  NULL,
    KaynakDeger   NVARCHAR(30)  NULL,
    DuzeltmeTipi  NVARCHAR(80)  NULL,
    CONSTRAINT PK_GunlukDoluluk PRIMARY KEY (Tarih, BarajID)
);
GO

WITH Ham AS (
    SELECT s.Tarih AS TarihMetin, v.BarajID, v.Deger
    FROM stg.BarajDoluluk s
    CROSS APPLY (VALUES
        (1, s.Omerli), (2, s.Darlik), (3, s.Elmali), (4, s.Terkos), (5, s.Alibey),
        (6, s.Buyukcekmece), (7, s.Sazlidere), (8, s.Kazandere), (9, s.Pabucdere), (10, s.Istrancalar)
    ) v (BarajID, Deger)
),
Donusum AS (
    SELECT
        CASE WHEN TarihMetin LIKE N'%.%.%'
             THEN DATEFROMPARTS(CAST(PARSENAME(TarihMetin, 1) AS INT),
                                CAST(PARSENAME(TarihMetin, 2) AS INT),
                                CAST(PARSENAME(TarihMetin, 3) AS INT))
             ELSE TRY_CONVERT(DATE, TarihMetin, 23)
        END AS Tarih,
        BarajID,
        Deger AS KaynakDeger,
        CASE WHEN TarihMetin LIKE N'%.%.%' THEN 1 ELSE 0 END AS YuzdeFormati,
        TRY_CONVERT(FLOAT, Deger) AS DegerSayi
    FROM Ham
)
INSERT INTO fact.GunlukDoluluk (Tarih, BarajID, DolulukOrani, KaynakDeger, DuzeltmeTipi)
SELECT
    Tarih,
    BarajID,
    CAST(CASE WHEN BarajID = 5 AND Tarih < '2009-01-01' AND DegerSayi = 0 THEN NULL
              WHEN YuzdeFormati = 1 THEN DegerSayi / 100.0
              ELSE DegerSayi END AS DECIMAL(9,6)),
    KaynakDeger,
    CASE WHEN BarajID = 5 AND Tarih < '2009-01-01' AND DegerSayi = 0 THEN N'Ölçüm yok: 0 değeri NULL yapıldı'
         WHEN YuzdeFormati = 1 THEN N'Tarih formatı ve yüzde ölçeği düzeltildi'
    END
FROM Donusum;
GO

-- Tek günlük sıçramalar: önceki ve sonraki güne göre 15 puandan fazla sapan,
-- komşuları birbirine yakın (5 puan) olan değerler.
DROP TABLE IF EXISTS #Sicrama;

WITH Komsu AS (
    SELECT Tarih, BarajID, DolulukOrani,
           LAG(DolulukOrani)  OVER (PARTITION BY BarajID ORDER BY Tarih) AS Onceki,
           LEAD(DolulukOrani) OVER (PARTITION BY BarajID ORDER BY Tarih) AS Sonraki
    FROM fact.GunlukDoluluk
)
SELECT Tarih, BarajID
INTO #Sicrama
FROM Komsu
WHERE ABS(DolulukOrani - Onceki)  > 0.15
  AND ABS(DolulukOrani - Sonraki) > 0.15
  AND ABS(Onceki - Sonraki)       < 0.05;

-- Aynı gün 5 veya daha fazla barajda sıçrama varsa o günün satırı bütünüyle hatalı kabul edilir.
WITH Hedef AS (
    SELECT Tarih, BarajID FROM #Sicrama
    UNION
    SELECT f.Tarih, f.BarajID
    FROM fact.GunlukDoluluk f
    WHERE f.Tarih IN (SELECT Tarih FROM #Sicrama GROUP BY Tarih HAVING COUNT(*) >= 5)
),
Komsu AS (
    SELECT Tarih, BarajID,
           LAG(DolulukOrani)  OVER (PARTITION BY BarajID ORDER BY Tarih) AS Onceki,
           LEAD(DolulukOrani) OVER (PARTITION BY BarajID ORDER BY Tarih) AS Sonraki
    FROM fact.GunlukDoluluk
)
UPDATE f
SET DolulukOrani = CAST((k.Onceki + k.Sonraki) / 2 AS DECIMAL(9,6)),
    DuzeltmeTipi = N'Tek günlük sıçrama: komşu günlerin ortalaması'
FROM fact.GunlukDoluluk f
JOIN Hedef h ON h.Tarih = f.Tarih AND h.BarajID = f.BarajID
JOIN Komsu k ON k.Tarih = f.Tarih AND k.BarajID = f.BarajID
WHERE k.Onceki IS NOT NULL AND k.Sonraki IS NOT NULL;

DROP TABLE IF EXISTS #Sicrama;
GO

/* =================================================================
   2) fact.GunlukYagis
   ================================================================= */
CREATE TABLE fact.GunlukYagis (
    Tarih     DATE          NOT NULL REFERENCES dim.Tarih(Tarih),
    BarajID   TINYINT       NOT NULL REFERENCES dim.Baraj(BarajID),
    YagisMm   DECIMAL(7,2)  NULL,
    CONSTRAINT PK_GunlukYagis PRIMARY KEY (Tarih, BarajID)
);
GO

INSERT INTO fact.GunlukYagis (Tarih, BarajID, YagisMm)
SELECT
    TRY_CONVERT(DATE, s.Tarih, 23),
    v.BarajID,
    CAST(TRY_CONVERT(FLOAT, v.Deger) AS DECIMAL(7,2))
FROM stg.YagisVeVerilenSu s
CROSS APPLY (VALUES
    (1, s.Omerli), (2, s.Darlik), (3, s.Elmali), (4, s.Terkos), (5, s.Alibey),
    (6, s.Buyukcekmece), (7, s.Sazlidere), (8, s.Kazandere), (9, s.Pabucdere), (10, s.Istrancalar)
) v (BarajID, Deger);
GO

/* =================================================================
   3) fact.GunlukVerilenSu
   Kaynakta "İstanbul günlük tüketim" olarak adlandırılan alan; aylık
   toplamları "İstanbul'a Verilen Temiz Su" verisiyle örtüştüğü için
   şehre verilen su olarak modellenmiştir.
   ================================================================= */
CREATE TABLE fact.GunlukVerilenSu (
    Tarih        DATE NOT NULL PRIMARY KEY REFERENCES dim.Tarih(Tarih),
    VerilenSuM3  INT  NOT NULL
);
GO

INSERT INTO fact.GunlukVerilenSu (Tarih, VerilenSuM3)
SELECT TRY_CONVERT(DATE, Tarih, 23), TRY_CONVERT(INT, GunlukSuM3)
FROM stg.YagisVeVerilenSu
WHERE TRY_CONVERT(INT, GunlukSuM3) IS NOT NULL;
GO

/* =================================================================
   4) fact.AylikVerilenSu
   - 2009-2019 bin m³ -> m³ (x1000)
   - Günlük verinin tam olduğu aylarda, günlük toplamdan %10'dan fazla
     sapan aylık değer hatalı kabul edilir ve günlük toplamla değiştirilir
     (Aralık 2019).
   ================================================================= */
CREATE TABLE fact.AylikVerilenSu (
    Yil           SMALLINT      NOT NULL,
    Ay            TINYINT       NOT NULL,
    AyBaslangic   DATE          NOT NULL REFERENCES dim.Tarih(Tarih),
    VerilenSuM3   BIGINT        NOT NULL,
    KaynakDeger   NVARCHAR(30)  NULL,
    DuzeltmeTipi  NVARCHAR(80)  NULL,
    CONSTRAINT PK_AylikVerilenSu PRIMARY KEY (Yil, Ay)
);
GO

WITH AyNo AS (
    SELECT * FROM (VALUES
        (N'Ocak', 1), (N'Şubat', 2), (N'Mart', 3), (N'Nisan', 4), (N'Mayıs', 5), (N'Haziran', 6),
        (N'Temmuz', 7), (N'Ağustos', 8), (N'Eylül', 9), (N'Ekim', 10), (N'Kasım', 11), (N'Aralık', 12)
    ) a (AyAdi, Ay)
),
Ham AS (
    SELECT TRIM(s.Ay) AS AyAdi, v.Yil, v.Deger
    FROM stg.TemizSuVerilen s
    CROSS APPLY (VALUES
        (2009, s.Y2009), (2010, s.Y2010), (2011, s.Y2011), (2012, s.Y2012),
        (2013, s.Y2013), (2014, s.Y2014), (2015, s.Y2015), (2016, s.Y2016),
        (2017, s.Y2017), (2018, s.Y2018), (2019, s.Y2019), (2020, s.Y2020),
        (2021, s.Y2021), (2022, s.Y2022), (2023, s.Y2023), (2024, s.Y2024)
    ) v (Yil, Deger)
    WHERE v.Deger IS NOT NULL
),
Birim AS (
    SELECT h.Yil, a.Ay, h.Deger AS KaynakDeger,
           CAST(ROUND(TRY_CONVERT(FLOAT, h.Deger) * CASE WHEN h.Yil <= 2019 THEN 1000 ELSE 1 END, 0) AS BIGINT) AS M3
    FROM Ham h
    JOIN AyNo a ON a.AyAdi = h.AyAdi
),
Gunluk AS (
    SELECT YEAR(Tarih) AS Yil, MONTH(Tarih) AS Ay,
           SUM(CAST(VerilenSuM3 AS BIGINT)) AS GunlukToplam,
           COUNT(*) AS GunSayisi
    FROM fact.GunlukVerilenSu
    GROUP BY YEAR(Tarih), MONTH(Tarih)
),
Kontrol AS (
    SELECT b.*, g.GunlukToplam,
           CASE WHEN g.GunSayisi = DAY(EOMONTH(DATEFROMPARTS(b.Yil, b.Ay, 1)))
                 AND ABS(b.M3 - g.GunlukToplam) > 0.10 * g.GunlukToplam
                THEN 1 ELSE 0 END AS Hatali
    FROM Birim b
    LEFT JOIN Gunluk g ON g.Yil = b.Yil AND g.Ay = b.Ay
)
INSERT INTO fact.AylikVerilenSu (Yil, Ay, AyBaslangic, VerilenSuM3, KaynakDeger, DuzeltmeTipi)
SELECT
    Yil, Ay, DATEFROMPARTS(Yil, Ay, 1),
    CASE WHEN Hatali = 1 THEN GunlukToplam ELSE M3 END,
    KaynakDeger,
    CASE WHEN Hatali = 1 THEN N'Hatalı değer: günlük verilerin toplamı kullanıldı'
         WHEN Yil <= 2019 THEN N'Birim dönüşümü: bin m³ -> m³'
    END
FROM Kontrol;
GO

/* =================================================================
   5) fact.IlceYillikTuketim (2015-2023)
   - 2015-2022: yıllık dosya (2015 için güncel kaynak esas alınır)
   - 2023: aylık dosyanın 12 ay toplamı, GENEL TOPLAM satırı hariç
   - İlçe adları dim.IlceAdEslestirme ile standartlaştırılır
   - 2000-2014 verisi yöntem farkı nedeniyle analiz dışıdır (stg'de durur)
   ================================================================= */
CREATE TABLE fact.IlceYillikTuketim (
    Yil         SMALLINT     NOT NULL,
    IlceID      TINYINT      NOT NULL REFERENCES dim.Ilce(IlceID),
    TuketimM3   BIGINT       NOT NULL,
    Kaynak      NVARCHAR(40) NOT NULL,
    CONSTRAINT PK_IlceYillikTuketim PRIMARY KEY (Yil, IlceID)
);
GO

WITH Yillik AS (
    SELECT TRIM(s.Ilce) AS KaynakAd, v.Yil, TRY_CONVERT(BIGINT, v.Deger) AS M3,
           N'İlçe tüketimi 2015-2022' AS Kaynak
    FROM stg.IlceTuketim_2015_2022 s
    CROSS APPLY (VALUES
        (2015, s.Y2015), (2016, s.Y2016), (2017, s.Y2017), (2018, s.Y2018),
        (2019, s.Y2019), (2020, s.Y2020), (2021, s.Y2021), (2022, s.Y2022)
    ) v (Yil, Deger)
),
Aylik2023 AS (
    SELECT TRIM(s.Ilce) AS KaynakAd, 2023 AS Yil,
           CAST(ROUND(SUM(TRY_CONVERT(FLOAT, v.Deger)), 0) AS BIGINT) AS M3,
           N'İlçe tüketimi 2023 (12 ay toplamı)' AS Kaynak
    FROM stg.IlceTuketim_2023 s
    CROSS APPLY (VALUES
        (s.M01), (s.M02), (s.M03), (s.M04), (s.M05), (s.M06),
        (s.M07), (s.M08), (s.M09), (s.M10), (s.M11), (s.M12)
    ) v (Deger)
    WHERE s.Ilce IS NOT NULL
      AND TRIM(s.Ilce) <> N'GENEL TOPLAM'
    GROUP BY TRIM(s.Ilce)
),
Tum AS (
    SELECT * FROM Yillik
    UNION ALL
    SELECT * FROM Aylik2023
)
INSERT INTO fact.IlceYillikTuketim (Yil, IlceID, TuketimM3, Kaynak)
SELECT t.Yil, e.IlceID, t.M3, t.Kaynak
FROM Tum t
JOIN dim.IlceAdEslestirme e ON e.KaynakAd = t.KaynakAd
WHERE e.IlceID IS NOT NULL
  AND t.M3 IS NOT NULL;
GO

-- 2015 aykırı değer kontrolü: güncel kaynaktaki 2015 değeri 2016'nın %30'undan fazla
-- üzerindeyse ve eski kaynaktaki 2015 değeri 2016 ile tutarlıysa (±%10) eski değer kullanılır.
WITH Kontrol AS (
    SELECT t.IlceID,
           t.TuketimM3                   AS Yeni2015,
           t16.TuketimM3                 AS T2016,
           TRY_CONVERT(BIGINT, a.Y2015)  AS Eski2015
    FROM fact.IlceYillikTuketim t
    JOIN fact.IlceYillikTuketim t16 ON t16.IlceID = t.IlceID AND t16.Yil = 2016
    JOIN dim.IlceAdEslestirme e     ON e.IlceID = t.IlceID
    JOIN stg.IlceTuketim_2000_2015 a ON TRIM(a.Ilce) = e.KaynakAd
    WHERE t.Yil = 2015
)
UPDATE t
SET TuketimM3 = k.Eski2015,
    Kaynak    = N'2015 aykırı değer: eski kaynak değeri'
FROM fact.IlceYillikTuketim t
JOIN Kontrol k ON k.IlceID = t.IlceID
WHERE t.Yil = 2015
  AND k.Yeni2015 > 1.3 * k.T2016
  AND k.Eski2015 BETWEEN 0.9 * k.T2016 AND 1.1 * k.T2016;
GO

SELECT 'fact.GunlukDoluluk' AS Tablo, COUNT(*) AS SatirSayisi FROM fact.GunlukDoluluk
UNION ALL SELECT 'fact.GunlukYagis', COUNT(*) FROM fact.GunlukYagis
UNION ALL SELECT 'fact.GunlukVerilenSu', COUNT(*) FROM fact.GunlukVerilenSu
UNION ALL SELECT 'fact.AylikVerilenSu', COUNT(*) FROM fact.AylikVerilenSu
UNION ALL SELECT 'fact.IlceYillikTuketim', COUNT(*) FROM fact.IlceYillikTuketim;
GO
