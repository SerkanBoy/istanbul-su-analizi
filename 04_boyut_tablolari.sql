/* 04_boyut_tablolari.sql
   dim.Baraj, dim.Ilce, dim.IlceAdEslestirme, dim.Tarih */

USE IstanbulSuDB;
GO

DROP TABLE IF EXISTS fact.GunlukDoluluk;
DROP TABLE IF EXISTS fact.GunlukYagis;
DROP TABLE IF EXISTS fact.GunlukVerilenSu;
DROP TABLE IF EXISTS fact.AylikVerilenSu;
DROP TABLE IF EXISTS fact.IlceYillikTuketim;
DROP TABLE IF EXISTS dim.IlceAdEslestirme;
DROP TABLE IF EXISTS dim.Ilce;
DROP TABLE IF EXISTS dim.Baraj;
DROP TABLE IF EXISTS dim.Tarih;
GO

/* ---------------------------------------------------------------
   dim.Baraj
   Kapasite: İSKİ azami biriktirme hacmi (milyon m³), toplam 868,683
   --------------------------------------------------------------- */
CREATE TABLE dim.Baraj (
    BarajID              TINYINT       NOT NULL PRIMARY KEY,
    BarajAdi             NVARCHAR(30)  NOT NULL,
    Yaka                 NVARCHAR(10)  NOT NULL,
    KapasiteMilyonM3     DECIMAL(9,3)  NOT NULL,
    SiraNo               TINYINT       NOT NULL
);

INSERT INTO dim.Baraj (BarajID, BarajAdi, Yaka, KapasiteMilyonM3, SiraNo) VALUES
 (1, N'Ömerli', N'Anadolu', 235.371, 1),
 (2, N'Darlık', N'Anadolu', 107.500, 4),
 (3, N'Elmalı', N'Anadolu', 9.600, 9),
 (4, N'Terkos', N'Avrupa', 162.241, 2),
 (5, N'Alibey', N'Avrupa', 34.143, 7),
 (6, N'Büyükçekmece', N'Avrupa', 148.943, 3),
 (7, N'Sazlıdere', N'Avrupa', 88.730, 5),
 (8, N'Kazandere', N'Avrupa', 17.424, 8),
 (9, N'Pabuçdere', N'Avrupa', 58.500, 6),
 (10, N'Istrancalar', N'Avrupa', 6.231, 10);
GO

/* ---------------------------------------------------------------
   dim.Ilce
   --------------------------------------------------------------- */
CREATE TABLE dim.Ilce (
    IlceID    TINYINT      NOT NULL PRIMARY KEY,
    IlceAdi   NVARCHAR(30) NOT NULL UNIQUE,
    Yaka      NVARCHAR(10) NOT NULL
);

INSERT INTO dim.Ilce (IlceID, IlceAdi, Yaka) VALUES
 (1,  N'Adalar',        N'Anadolu'),
 (2,  N'Arnavutköy',    N'Avrupa'),
 (3,  N'Ataşehir',      N'Anadolu'),
 (4,  N'Avcılar',       N'Avrupa'),
 (5,  N'Bağcılar',      N'Avrupa'),
 (6,  N'Bahçelievler',  N'Avrupa'),
 (7,  N'Bakırköy',      N'Avrupa'),
 (8,  N'Başakşehir',    N'Avrupa'),
 (9,  N'Bayrampaşa',    N'Avrupa'),
 (10, N'Beşiktaş',      N'Avrupa'),
 (11, N'Beykoz',        N'Anadolu'),
 (12, N'Beylikdüzü',    N'Avrupa'),
 (13, N'Beyoğlu',       N'Avrupa'),
 (14, N'Büyükçekmece',  N'Avrupa'),
 (15, N'Çatalca',       N'Avrupa'),
 (16, N'Çekmeköy',      N'Anadolu'),
 (17, N'Esenler',       N'Avrupa'),
 (18, N'Esenyurt',      N'Avrupa'),
 (19, N'Eyüpsultan',    N'Avrupa'),
 (20, N'Fatih',         N'Avrupa'),
 (21, N'Gaziosmanpaşa', N'Avrupa'),
 (22, N'Güngören',      N'Avrupa'),
 (23, N'Kadıköy',       N'Anadolu'),
 (24, N'Kağıthane',     N'Avrupa'),
 (25, N'Kartal',        N'Anadolu'),
 (26, N'Küçükçekmece',  N'Avrupa'),
 (27, N'Maltepe',       N'Anadolu'),
 (28, N'Pendik',        N'Anadolu'),
 (29, N'Sancaktepe',    N'Anadolu'),
 (30, N'Sarıyer',       N'Avrupa'),
 (31, N'Silivri',       N'Avrupa'),
 (32, N'Sultanbeyli',   N'Anadolu'),
 (33, N'Sultangazi',    N'Avrupa'),
 (34, N'Şile',          N'Anadolu'),
 (35, N'Şişli',         N'Avrupa'),
 (36, N'Tuzla',         N'Anadolu'),
 (37, N'Ümraniye',      N'Anadolu'),
 (38, N'Üsküdar',       N'Anadolu'),
 (39, N'Zeytinburnu',   N'Avrupa');
GO

/* ---------------------------------------------------------------
   dim.IlceAdEslestirme
   Kaynak dosyalardaki ilçe yazımlarını dim.Ilce ile eşler.
   IlceID NULL olan kayıtlar (İstanbul dışı satırlar) analiz dışıdır.
   --------------------------------------------------------------- */
CREATE TABLE dim.IlceAdEslestirme (
    KaynakAd  NVARCHAR(50) NOT NULL PRIMARY KEY,
    IlceID    TINYINT      NULL REFERENCES dim.Ilce(IlceID),
    Not_      NVARCHAR(100) NULL
);

INSERT INTO dim.IlceAdEslestirme (KaynakAd, IlceID, Not_) VALUES
 (N'ADALAR', 1, NULL), (N'ARNAVUTKÖY', 2, NULL), (N'ATAŞEHİR', 3, NULL),
 (N'AVCILAR', 4, NULL), (N'BAĞCILAR', 5, NULL), (N'BAHÇELİEVLER', 6, NULL),
 (N'BAKIRKÖY', 7, NULL), (N'BAŞAKŞEHİR', 8, NULL), (N'BAYRAMPAŞA', 9, NULL),
 (N'BEŞİKTAŞ', 10, NULL), (N'BEYKOZ', 11, NULL), (N'BEYLİKDÜZÜ', 12, NULL),
 (N'BEYOĞLU', 13, NULL), (N'B.ÇEKMECE', 14, N'Kısaltma'), (N'ÇATALCA', 15, NULL),
 (N'ÇEKMEKÖY', 16, NULL), (N'ESENLER', 17, NULL), (N'ESENYURT', 18, NULL),
 (N'EYÜPSULTAN', 19, NULL), (N'FATİH', 20, NULL), (N'G.O.PAŞA', 21, N'Kısaltma'),
 (N'GOP', 21, N'Kısaltma'), (N'GÜNGÖREN', 22, NULL), (N'KADIKÖY', 23, NULL),
 (N'KAĞITHANE', 24, NULL), (N'KARTAL', 25, NULL), (N'K.ÇEKMECE', 26, N'Kısaltma'),
 (N'MALTEPE', 27, NULL), (N'PENDİK', 28, NULL), (N'SANCAKTEPE', 29, NULL),
 (N'SARIYER', 30, NULL), (N'SİLİVRİ', 31, NULL), (N'SULTANBEYLİ', 32, NULL),
 (N'SULTANGAZİ', 33, NULL), (N'SALTANGAZİ', 33, N'Kaynakta yazım hatası'),
 (N'ŞİLE', 34, NULL), (N'ŞİŞLİ', 35, NULL), (N'TUZLA', 36, NULL),
 (N'ÜMRANİYE', 37, NULL), (N'ÜSKÜDAR', 38, NULL), (N'ZEYTİNBURNU', 39, NULL),
 (N'KOCAELİ', NULL, N'İstanbul dışı'), (N'GEBZE-İSKİ', NULL, N'İstanbul dışı');
GO

/* ---------------------------------------------------------------
   dim.Tarih  (2000-01-01 .. 2024-12-31)
   HidrolojikYil: Ekim ayında başlar (ör. Ekim 2022 - Eylül 2023 = 2023)
   --------------------------------------------------------------- */
CREATE TABLE dim.Tarih (
    Tarih          DATE         NOT NULL PRIMARY KEY,
    Yil            SMALLINT     NOT NULL,
    Ceyrek         TINYINT      NOT NULL,
    Ay             TINYINT      NOT NULL,
    AyAdi          NVARCHAR(10) NOT NULL,
    AyKisa         NVARCHAR(3)  NOT NULL,
    YilAy          INT          NOT NULL,
    YilAyEtiket    NVARCHAR(10) NOT NULL,
    Gun            TINYINT      NOT NULL,
    HaftaninGunu   TINYINT      NOT NULL,
    GunAdi         NVARCHAR(10) NOT NULL,
    HaftaSonu      BIT          NOT NULL,
    Mevsim         NVARCHAR(10) NOT NULL,
    MevsimSira     TINYINT      NOT NULL,
    HidrolojikYil  SMALLINT     NOT NULL
);

WITH Sayilar AS (
    SELECT TOP (DATEDIFF(DAY, '2000-01-01', '2024-12-31') + 1)
           CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS INT) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
),
Gunler AS (
    SELECT DATEADD(DAY, n, CAST('2000-01-01' AS DATE)) AS Tarih FROM Sayilar
)
INSERT INTO dim.Tarih
SELECT
    g.Tarih,
    YEAR(g.Tarih),
    DATEPART(QUARTER, g.Tarih),
    MONTH(g.Tarih),
    a.AyAdi,
    a.AyKisa,
    YEAR(g.Tarih) * 100 + MONTH(g.Tarih),
    CONCAT(a.AyKisa, N' ', YEAR(g.Tarih)),
    DAY(g.Tarih),
    hg.HaftaninGunu,
    CHOOSE(hg.HaftaninGunu, N'Pazartesi', N'Salı', N'Çarşamba', N'Perşembe', N'Cuma', N'Cumartesi', N'Pazar'),
    CASE WHEN hg.HaftaninGunu IN (6, 7) THEN 1 ELSE 0 END,
    CASE WHEN MONTH(g.Tarih) IN (12, 1, 2) THEN N'Kış'
         WHEN MONTH(g.Tarih) IN (3, 4, 5)  THEN N'İlkbahar'
         WHEN MONTH(g.Tarih) IN (6, 7, 8)  THEN N'Yaz'
         ELSE N'Sonbahar' END,
    CASE WHEN MONTH(g.Tarih) IN (12, 1, 2) THEN 1
         WHEN MONTH(g.Tarih) IN (3, 4, 5)  THEN 2
         WHEN MONTH(g.Tarih) IN (6, 7, 8)  THEN 3
         ELSE 4 END,
    YEAR(g.Tarih) + CASE WHEN MONTH(g.Tarih) >= 10 THEN 1 ELSE 0 END
FROM Gunler g
CROSS APPLY (SELECT (DATEDIFF(DAY, '19000101', g.Tarih) % 7) + 1 AS HaftaninGunu) hg   -- 1900-01-01 Pazartesi
CROSS APPLY (
    SELECT CHOOSE(MONTH(g.Tarih), N'Ocak', N'Şubat', N'Mart', N'Nisan', N'Mayıs', N'Haziran',
                  N'Temmuz', N'Ağustos', N'Eylül', N'Ekim', N'Kasım', N'Aralık') AS AyAdi,
           CHOOSE(MONTH(g.Tarih), N'Oca', N'Şub', N'Mar', N'Nis', N'May', N'Haz',
                  N'Tem', N'Ağu', N'Eyl', N'Eki', N'Kas', N'Ara') AS AyKisa
) a;
GO
