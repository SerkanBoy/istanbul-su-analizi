/* 08_analiz_sorgulari.sql
   İstanbul Su Kaynakları Analizi - iş soruları

   A. Baraj doluluğu
      A1. Yıllara göre genel doluluk ve yıllık değişim
      A2. Her yılın en düşük doluluk günü
      A3. Genel doluluğun %30'un altında kaldığı kesintisiz dönemler
      A4. Baraj karnesi (2011-2023)
      A5. Avrupa ve Anadolu yakası doluluk karşılaştırması
      A6. Mevsimsellik: ay bazında doluluk ve aylık net değişim
   B. Yağış
      B1. Aylık yağış ile aylık doluluk değişimi arasındaki korelasyon (baraj bazında)
      B2. En yağışlı 10 gün ve sonraki 7 günde doluluk artışı
   C. Şehre verilen su
      C1. Yıllık verilen su ve büyüme
      C2. Mevsim ve gün tipine göre talep
      C3. Rezervin yeteceği gün sayısı (ay sonları)
   D. İlçe tüketimi ve su dengesi
      D1. 2023 ilçe sıralaması ve kümülatif pay
      D2. 2015-2023 ilçe büyümesi (yıllık bileşik büyüme)
      D3. Yakalara göre yıllık tüketim
      D4. Verilen su ve tahakkuk eden tüketim farkı */

USE IstanbulSuDB;
GO

/* A1. Yıllara göre genel doluluk ve yıllık değişim (tam yıllar) */
WITH Yillik AS (
    SELECT YEAR(Tarih) AS Yil,
           AVG(GenelDolulukOrani) AS OrtDoluluk,
           MIN(GenelDolulukOrani) AS MinDoluluk,
           MAX(GenelDolulukOrani) AS MaxDoluluk
    FROM rpt.vw_GunlukGenelDoluluk
    WHERE YEAR(Tarih) BETWEEN 2001 AND 2023
    GROUP BY YEAR(Tarih)
)
SELECT
    Yil,
    CAST(OrtDoluluk * 100 AS DECIMAL(5,1)) AS OrtDolulukYuzde,
    CAST(MinDoluluk * 100 AS DECIMAL(5,1)) AS MinDolulukYuzde,
    CAST(MaxDoluluk * 100 AS DECIMAL(5,1)) AS MaxDolulukYuzde,
    CAST((OrtDoluluk - LAG(OrtDoluluk) OVER (ORDER BY Yil)) * 100 AS DECIMAL(5,1)) AS OncekiYilaGorePuan,
    RANK() OVER (ORDER BY OrtDoluluk) AS KurakSirasi
FROM Yillik
ORDER BY Yil;

/* A2. Her yılın en düşük doluluk günü */
WITH Sirali AS (
    SELECT YEAR(Tarih) AS Yil, Tarih, GenelDolulukOrani,
           ROW_NUMBER() OVER (PARTITION BY YEAR(Tarih) ORDER BY GenelDolulukOrani, Tarih) AS Sira
    FROM rpt.vw_GunlukGenelDoluluk
)
SELECT Yil, Tarih AS EnDusukGun, CAST(GenelDolulukOrani * 100 AS DECIMAL(5,2)) AS DolulukYuzde
FROM Sirali
WHERE Sira = 1
ORDER BY DolulukYuzde;

/* A3. %30 altındaki kesintisiz dönemler (gaps & islands) */
WITH Kritik AS (
    SELECT Tarih, GenelDolulukOrani,
           DATEADD(DAY, -CAST(ROW_NUMBER() OVER (ORDER BY Tarih) AS INT), Tarih) AS Grup
    FROM rpt.vw_GunlukGenelDoluluk
    WHERE GenelDolulukOrani < 0.30
)
SELECT TOP (10)
    MIN(Tarih) AS Baslangic,
    MAX(Tarih) AS Bitis,
    COUNT(*)   AS GunSayisi,
    CAST(MIN(GenelDolulukOrani) * 100 AS DECIMAL(5,2)) AS EnDusukYuzde
FROM Kritik
GROUP BY Grup
ORDER BY GunSayisi DESC;

/* A4. Baraj karnesi (2011-2023) */
SELECT
    b.BarajAdi,
    b.Yaka,
    b.KapasiteMilyonM3,
    CAST(AVG(d.DolulukOrani) * 100 AS DECIMAL(5,1))                 AS OrtDolulukYuzde,
    CAST(STDEV(d.DolulukOrani) * 100 AS DECIMAL(5,1))               AS StdSapmaPuan,
    CAST(MIN(d.DolulukOrani) * 100 AS DECIMAL(5,1))                 AS MinYuzde,
    SUM(CASE WHEN d.DolulukOrani >= 0.999 THEN 1 ELSE 0 END)        AS TamDoluGun,
    SUM(CASE WHEN d.DolulukOrani < 0.10  THEN 1 ELSE 0 END)         AS YuzdeOnAltiGun,
    RANK() OVER (ORDER BY STDEV(d.DolulukOrani))                    AS IstikrarSirasi
FROM rpt.vw_GunlukDoluluk d
JOIN rpt.vw_Baraj b ON b.BarajID = d.BarajID
WHERE d.Tarih BETWEEN '2011-01-01' AND '2023-12-31'
GROUP BY b.BarajAdi, b.Yaka, b.KapasiteMilyonM3
ORDER BY IstikrarSirasi;

/* A5. Yakalara göre yıllık ortalama doluluk (kapasite ağırlıklı) */
WITH GunlukYaka AS (
    SELECT d.Tarih, b.Yaka,
           SUM(d.SuHacmiM3) / NULLIF(SUM(d.KapasiteM3), 0) AS Doluluk
    FROM rpt.vw_GunlukDoluluk d
    JOIN rpt.vw_Baraj b ON b.BarajID = d.BarajID
    WHERE YEAR(d.Tarih) BETWEEN 2009 AND 2023
    GROUP BY d.Tarih, b.Yaka
)
SELECT
    YEAR(Tarih) AS Yil,
    CAST(AVG(CASE WHEN Yaka = N'Anadolu' THEN Doluluk END) * 100 AS DECIMAL(5,1)) AS AnadoluYuzde,
    CAST(AVG(CASE WHEN Yaka = N'Avrupa'  THEN Doluluk END) * 100 AS DECIMAL(5,1)) AS AvrupaYuzde,
    CAST((AVG(CASE WHEN Yaka = N'Anadolu' THEN Doluluk END)
        - AVG(CASE WHEN Yaka = N'Avrupa' THEN Doluluk END)) * 100 AS DECIMAL(5,1)) AS FarkPuan
FROM GunlukYaka
GROUP BY YEAR(Tarih)
ORDER BY Yil;

/* A6. Mevsimsellik: ay bazında ortalama doluluk ve ay içi net değişim (2001-2023) */
WITH AySonu AS (
    SELECT g.Tarih, g.GenelDolulukOrani,
           FIRST_VALUE(g.GenelDolulukOrani) OVER (PARTITION BY YEAR(g.Tarih), MONTH(g.Tarih) ORDER BY g.Tarih) AS AyIlkGun,
           LAST_VALUE(g.GenelDolulukOrani)  OVER (PARTITION BY YEAR(g.Tarih), MONTH(g.Tarih) ORDER BY g.Tarih
                                                  ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS AySonGun
    FROM rpt.vw_GunlukGenelDoluluk g
    WHERE YEAR(g.Tarih) BETWEEN 2001 AND 2023
),
AyBazli AS (
    SELECT YEAR(Tarih) AS Yil, MONTH(Tarih) AS Ay,
           AVG(GenelDolulukOrani) AS OrtDoluluk,
           MAX(AySonGun) - MAX(AyIlkGun) AS NetDegisim
    FROM AySonu
    GROUP BY YEAR(Tarih), MONTH(Tarih)
)
SELECT
    a.Ay,
    t.AyAdi,
    CAST(AVG(a.OrtDoluluk) * 100 AS DECIMAL(5,1)) AS OrtDolulukYuzde,
    CAST(AVG(a.NetDegisim) * 100 AS DECIMAL(5,2)) AS OrtNetDegisimPuan,
    SUM(CASE WHEN a.NetDegisim > 0 THEN 1 ELSE 0 END) AS ArtisGorulenYil
FROM AyBazli a
JOIN (SELECT DISTINCT Ay, AyAdi FROM dim.Tarih) t ON t.Ay = a.Ay
GROUP BY a.Ay, t.AyAdi
ORDER BY a.Ay;

/* B1. Aylık yağış toplamı ile aylık doluluk değişimi arasındaki
       Pearson korelasyonu (baraj bazında, 2011-01 .. 2024-01) */
WITH AylikDoluluk AS (
    SELECT BarajID, YEAR(Tarih) AS Yil, MONTH(Tarih) AS Ay,
           MAX(CASE WHEN Tarih = EOMONTH(Tarih) THEN DolulukOrani END) AS AySonuDoluluk
    FROM rpt.vw_GunlukDoluluk
    GROUP BY BarajID, YEAR(Tarih), MONTH(Tarih)
),
Degisim AS (
    SELECT BarajID, Yil, Ay,
           AySonuDoluluk - LAG(AySonuDoluluk) OVER (PARTITION BY BarajID ORDER BY Yil, Ay) AS DolulukDegisimi
    FROM AylikDoluluk
),
AylikYagis AS (
    SELECT BarajID, YEAR(Tarih) AS Yil, MONTH(Tarih) AS Ay, SUM(YagisMm) AS YagisMm
    FROM rpt.vw_GunlukYagis
    GROUP BY BarajID, YEAR(Tarih), MONTH(Tarih)
    HAVING COUNT(*) = DAY(EOMONTH(DATEFROMPARTS(YEAR(MIN(Tarih)), MONTH(MIN(Tarih)), 1)))
),
Eslesme AS (
    SELECT ay.BarajID,
           CAST(ay.YagisMm AS FLOAT)        AS x,
           CAST(d.DolulukDegisimi AS FLOAT) AS y
    FROM AylikYagis ay
    JOIN Degisim d ON d.BarajID = ay.BarajID AND d.Yil = ay.Yil AND d.Ay = ay.Ay
    WHERE d.DolulukDegisimi IS NOT NULL
)
SELECT
    b.BarajAdi,
    COUNT(*) AS AySayisi,
    CAST((COUNT(*) * SUM(x * y) - SUM(x) * SUM(y))
         / SQRT((COUNT(*) * SUM(x * x) - SQUARE(SUM(x))) * (COUNT(*) * SUM(y * y) - SQUARE(SUM(y))))
         AS DECIMAL(4,2)) AS Korelasyon
FROM Eslesme e
JOIN rpt.vw_Baraj b ON b.BarajID = e.BarajID
GROUP BY b.BarajAdi
ORDER BY Korelasyon DESC;

/* B2. En yağışlı 10 gün (barajlar ortalaması) ve 7 gün sonraki doluluk artışı */
WITH GunlukOrtYagis AS (
    SELECT Tarih, AVG(YagisMm) AS OrtYagisMm
    FROM rpt.vw_GunlukYagis
    GROUP BY Tarih
),
EnYagisli AS (
    SELECT TOP (10) Tarih, OrtYagisMm
    FROM GunlukOrtYagis
    ORDER BY OrtYagisMm DESC
)
SELECT
    e.Tarih,
    CAST(e.OrtYagisMm AS DECIMAL(6,1))                          AS OrtYagisMm,
    CAST(g0.GenelDolulukOrani * 100 AS DECIMAL(5,2))            AS OncekiGunYuzde,
    CAST(g7.GenelDolulukOrani * 100 AS DECIMAL(5,2))            AS YediGunSonraYuzde,
    CAST((g7.GenelDolulukOrani - g0.GenelDolulukOrani) * 100 AS DECIMAL(5,2)) AS ArtisPuan
FROM EnYagisli e
JOIN rpt.vw_GunlukGenelDoluluk g0 ON g0.Tarih = DATEADD(DAY, -1, e.Tarih)
JOIN rpt.vw_GunlukGenelDoluluk g7 ON g7.Tarih = DATEADD(DAY,  7, e.Tarih)
ORDER BY e.OrtYagisMm DESC;

/* C1. Yıllık verilen su ve büyüme (2011-2023) */
WITH Yillik AS (
    SELECT YEAR(Tarih) AS Yil,
           SUM(CAST(VerilenSuM3 AS BIGINT)) AS ToplamM3,
           AVG(CAST(VerilenSuM3 AS BIGINT)) AS GunlukOrtM3,
           MAX(VerilenSuM3)                 AS EnYuksekGunM3
    FROM rpt.vw_GunlukVerilenSu
    WHERE YEAR(Tarih) BETWEEN 2011 AND 2023
    GROUP BY YEAR(Tarih)
)
SELECT
    Yil,
    CAST(ToplamM3 / 1e6 AS DECIMAL(8,1)) AS ToplamMilyonM3,
    GunlukOrtM3,
    EnYuksekGunM3,
    CAST(100.0 * (ToplamM3 - LAG(ToplamM3) OVER (ORDER BY Yil)) / LAG(ToplamM3) OVER (ORDER BY Yil) AS DECIMAL(5,1)) AS YillikBuyumeYuzde
FROM Yillik
ORDER BY Yil;

/* C2. Mevsim ve gün tipine göre günlük ortalama verilen su (2011-2023) */
SELECT
    t.Mevsim,
    CAST(AVG(CASE WHEN t.HaftaSonu = 0 THEN CAST(v.VerilenSuM3 AS FLOAT) END) AS BIGINT) AS HaftaIciOrtM3,
    CAST(AVG(CASE WHEN t.HaftaSonu = 1 THEN CAST(v.VerilenSuM3 AS FLOAT) END) AS BIGINT) AS HaftaSonuOrtM3,
    CAST(AVG(CAST(v.VerilenSuM3 AS FLOAT)) AS BIGINT)                                   AS GenelOrtM3,
    CAST(100.0 * AVG(CAST(v.VerilenSuM3 AS FLOAT))
         / (SELECT AVG(CAST(VerilenSuM3 AS FLOAT)) FROM rpt.vw_GunlukVerilenSu
            WHERE YEAR(Tarih) BETWEEN 2011 AND 2023) - 100 AS DECIMAL(5,1))             AS YillikOrtalamayaGoreYuzde
FROM rpt.vw_GunlukVerilenSu v
JOIN dim.Tarih t ON t.Tarih = v.Tarih
WHERE t.Yil BETWEEN 2011 AND 2023
GROUP BY t.Mevsim, t.MevsimSira
ORDER BY t.MevsimSira;

/* C3. Rezervin yeteceği gün sayısı: ay sonu su hacmi / son 30 günün ortalama verilen suyu
       (yağış ve yeni giriş olmadığı varsayımıyla) */
WITH Ortalama30 AS (
    SELECT Tarih,
           AVG(CAST(VerilenSuM3 AS FLOAT)) OVER (ORDER BY Tarih ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) AS Son30GunOrt
    FROM rpt.vw_GunlukVerilenSu
),
AySonlari AS (
    SELECT g.Tarih, g.ToplamSuHacmiM3, g.GenelDolulukOrani, o.Son30GunOrt
    FROM rpt.vw_GunlukGenelDoluluk g
    JOIN Ortalama30 o ON o.Tarih = g.Tarih
    WHERE g.Tarih = EOMONTH(g.Tarih)
)
SELECT TOP (12)
    Tarih,
    CAST(GenelDolulukOrani * 100 AS DECIMAL(5,1))  AS DolulukYuzde,
    CAST(ToplamSuHacmiM3 / 1e6 AS DECIMAL(8,1))    AS SuHacmiMilyonM3,
    CAST(ToplamSuHacmiM3 / Son30GunOrt AS INT)     AS YetecegiGun
FROM AySonlari
ORDER BY YetecegiGun;

/* D1. 2023 ilçe sıralaması, pay ve kümülatif pay */
WITH Ilce2023 AS (
    SELECT i.IlceAdi, i.Yaka, t.TuketimM3
    FROM rpt.vw_IlceYillikTuketim t
    JOIN rpt.vw_Ilce i ON i.IlceID = t.IlceID
    WHERE t.Yil = 2023
)
SELECT
    RANK() OVER (ORDER BY TuketimM3 DESC) AS Sira,
    IlceAdi,
    Yaka,
    CAST(TuketimM3 / 1e6 AS DECIMAL(6,2)) AS TuketimMilyonM3,
    CAST(100.0 * TuketimM3 / SUM(TuketimM3) OVER () AS DECIMAL(5,2)) AS PayYuzde,
    CAST(100.0 * SUM(TuketimM3) OVER (ORDER BY TuketimM3 DESC ROWS UNBOUNDED PRECEDING)
         / SUM(TuketimM3) OVER () AS DECIMAL(5,1)) AS KumulatifPayYuzde
FROM Ilce2023
ORDER BY Sira;

/* D2. 2015-2023 ilçe büyümesi (yıllık bileşik büyüme oranı) */
WITH Uclar AS (
    SELECT IlceID,
           MAX(CASE WHEN Yil = 2015 THEN TuketimM3 END) AS T2015,
           MAX(CASE WHEN Yil = 2023 THEN TuketimM3 END) AS T2023
    FROM rpt.vw_IlceYillikTuketim
    GROUP BY IlceID
)
SELECT
    RANK() OVER (ORDER BY CAST(u.T2023 AS FLOAT) / u.T2015 DESC) AS Sira,
    i.IlceAdi,
    CAST(u.T2015 / 1e6 AS DECIMAL(6,2)) AS T2015MilyonM3,
    CAST(u.T2023 / 1e6 AS DECIMAL(6,2)) AS T2023MilyonM3,
    CAST(100.0 * (u.T2023 - u.T2015) / u.T2015 AS DECIMAL(6,1))              AS ToplamArtisYuzde,
    CAST((POWER(CAST(u.T2023 AS FLOAT) / u.T2015, 1.0 / 8) - 1) * 100 AS DECIMAL(5,2)) AS YillikBilesikBuyumeYuzde
FROM Uclar u
JOIN rpt.vw_Ilce i ON i.IlceID = u.IlceID
ORDER BY Sira;

/* D3. Yakalara göre yıllık tüketim ve pay */
SELECT
    t.Yil,
    CAST(SUM(CASE WHEN i.Yaka = N'Avrupa'  THEN t.TuketimM3 END) / 1e6 AS DECIMAL(7,1)) AS AvrupaMilyonM3,
    CAST(SUM(CASE WHEN i.Yaka = N'Anadolu' THEN t.TuketimM3 END) / 1e6 AS DECIMAL(7,1)) AS AnadoluMilyonM3,
    CAST(100.0 * SUM(CASE WHEN i.Yaka = N'Avrupa' THEN t.TuketimM3 END) / SUM(t.TuketimM3) AS DECIMAL(5,1)) AS AvrupaPayYuzde
FROM rpt.vw_IlceYillikTuketim t
JOIN rpt.vw_Ilce i ON i.IlceID = t.IlceID
GROUP BY t.Yil
ORDER BY t.Yil;

/* D4. Şehre verilen su ile ilçelerde tahakkuk eden tüketim arasındaki fark */
SELECT
    Yil,
    CAST(VerilenSuM3   / 1e6 AS DECIMAL(8,1)) AS VerilenMilyonM3,
    CAST(TuketilenSuM3 / 1e6 AS DECIMAL(8,1)) AS TuketilenMilyonM3,
    CAST(FarkM3        / 1e6 AS DECIMAL(8,1)) AS FarkMilyonM3,
    CAST(FarkOrani * 100 AS DECIMAL(5,1))     AS FarkYuzde
FROM rpt.vw_YillikSuDengesi
ORDER BY Yil;
GO
