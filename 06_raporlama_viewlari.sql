/* 06_raporlama_viewlari.sql
   Power BI ve analiz sorgularının kullandığı view'lar (rpt şeması) */

USE IstanbulSuDB;
GO

CREATE OR ALTER VIEW rpt.vw_Baraj AS
SELECT
    BarajID,
    BarajAdi,
    Yaka,
    KapasiteMilyonM3,
    CAST(KapasiteMilyonM3 * 1000000 AS BIGINT) AS KapasiteM3,
    SiraNo
FROM dim.Baraj;
GO

CREATE OR ALTER VIEW rpt.vw_Ilce AS
SELECT IlceID, IlceAdi, Yaka
FROM dim.Ilce;
GO

CREATE OR ALTER VIEW rpt.vw_Tarih AS
SELECT *
FROM dim.Tarih
WHERE Tarih BETWEEN '2000-10-01' AND '2024-02-29';
GO

-- Baraj x gün. SuHacmiM3 ve KapasiteM3 toplanarak kapasite ağırlıklı genel doluluk hesaplanır.
CREATE OR ALTER VIEW rpt.vw_GunlukDoluluk AS
SELECT
    d.Tarih,
    d.BarajID,
    d.DolulukOrani,
    CASE WHEN d.DolulukOrani IS NOT NULL THEN b.KapasiteM3 END             AS KapasiteM3,
    CAST(d.DolulukOrani * b.KapasiteM3 AS DECIMAL(14,0))                   AS SuHacmiM3,
    CAST(CASE WHEN d.DuzeltmeTipi IS NULL THEN 0 ELSE 1 END AS BIT)        AS Duzeltildi
FROM fact.GunlukDoluluk d
JOIN rpt.vw_Baraj b ON b.BarajID = d.BarajID;
GO

-- İstanbul geneli günlük doluluk (kapasite ağırlıklı)
CREATE OR ALTER VIEW rpt.vw_GunlukGenelDoluluk AS
SELECT
    Tarih,
    CAST(SUM(SuHacmiM3) / NULLIF(SUM(KapasiteM3), 0) AS DECIMAL(9,6)) AS GenelDolulukOrani,
    SUM(SuHacmiM3)                                                   AS ToplamSuHacmiM3,
    COUNT(DolulukOrani)                                              AS OlculenBarajSayisi
FROM rpt.vw_GunlukDoluluk
GROUP BY Tarih;
GO

CREATE OR ALTER VIEW rpt.vw_GunlukYagis AS
SELECT Tarih, BarajID, YagisMm
FROM fact.GunlukYagis;
GO

CREATE OR ALTER VIEW rpt.vw_GunlukVerilenSu AS
SELECT Tarih, VerilenSuM3
FROM fact.GunlukVerilenSu;
GO

CREATE OR ALTER VIEW rpt.vw_AylikVerilenSu AS
SELECT
    Yil, Ay, AyBaslangic, VerilenSuM3,
    CAST(CASE WHEN DuzeltmeTipi LIKE N'Hatalı%' THEN 1 ELSE 0 END AS BIT) AS DegerDuzeltildi
FROM fact.AylikVerilenSu;
GO

CREATE OR ALTER VIEW rpt.vw_IlceYillikTuketim AS
SELECT
    t.Yil,
    t.IlceID,
    t.TuketimM3,
    LAG(t.TuketimM3) OVER (PARTITION BY t.IlceID ORDER BY t.Yil) AS OncekiYilM3
FROM fact.IlceYillikTuketim t;
GO

-- Şehre verilen su ile ilçelerde tahakkuk eden tüketim (2015-2023)
CREATE OR ALTER VIEW rpt.vw_YillikSuDengesi AS
WITH Verilen AS (
    SELECT Yil, SUM(VerilenSuM3) AS VerilenSuM3
    FROM fact.AylikVerilenSu
    GROUP BY Yil
    HAVING COUNT(*) = 12
),
Tuketilen AS (
    SELECT Yil, SUM(TuketimM3) AS TuketilenSuM3
    FROM fact.IlceYillikTuketim
    GROUP BY Yil
)
SELECT
    v.Yil,
    v.VerilenSuM3,
    t.TuketilenSuM3,
    v.VerilenSuM3 - t.TuketilenSuM3                                         AS FarkM3,
    CAST(1.0 * t.TuketilenSuM3 / v.VerilenSuM3 AS DECIMAL(6,4))             AS TuketimOrani,
    CAST(1.0 * (v.VerilenSuM3 - t.TuketilenSuM3) / v.VerilenSuM3 AS DECIMAL(6,4)) AS FarkOrani
FROM Verilen v
JOIN Tuketilen t ON t.Yil = v.Yil;
GO
