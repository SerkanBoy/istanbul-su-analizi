/* 02_staging_tablolari.sql
   Ham veri tabloları. Tüm alanlar metin olarak tutulur; tip dönüşümü ve
   temizlik 05_donusum_ve_temizleme.sql içinde yapılır. */

USE IstanbulSuDB;
GO

DROP TABLE IF EXISTS stg.BarajDoluluk;
DROP TABLE IF EXISTS stg.YagisVeVerilenSu;
DROP TABLE IF EXISTS stg.IlceTuketim_2000_2015;
DROP TABLE IF EXISTS stg.IlceTuketim_2015_2022;
DROP TABLE IF EXISTS stg.IlceTuketim_2023;
DROP TABLE IF EXISTS stg.TemizSuVerilen;
GO

-- İSKİ: İstanbul Barajları Günlük Doluluk Oranları (2000-10-23 .. 2024-02-19)
CREATE TABLE stg.BarajDoluluk (
    Tarih         NVARCHAR(30),
    Omerli        NVARCHAR(30),
    Darlik        NVARCHAR(30),
    Elmali        NVARCHAR(30),
    Terkos        NVARCHAR(30),
    Alibey        NVARCHAR(30),
    Buyukcekmece  NVARCHAR(30),
    Sazlidere     NVARCHAR(30),
    Kazandere     NVARCHAR(30),
    Pabucdere     NVARCHAR(30),
    Istrancalar   NVARCHAR(30)
);

-- İSKİ: İstanbul Barajlarında Yağış ve Günlük Tüketim Verileri (2011-01-01 .. 2024-02-18)
-- Baraj sütunları: barajlara düşen günlük yağış (kg/m² = mm)
-- GunlukSuM3     : şehre verilen günlük su (m³/gün)
CREATE TABLE stg.YagisVeVerilenSu (
    Tarih         NVARCHAR(30),
    Omerli        NVARCHAR(30),
    Darlik        NVARCHAR(30),
    Elmali        NVARCHAR(30),
    Terkos        NVARCHAR(30),
    Buyukcekmece  NVARCHAR(30),
    Sazlidere     NVARCHAR(30),
    Alibey        NVARCHAR(30),
    Kazandere     NVARCHAR(30),
    Pabucdere     NVARCHAR(30),
    Istrancalar   NVARCHAR(30),
    GunlukSuM3    NVARCHAR(30)
);

-- İSKİ: İlçe Bazında Su Tüketim Miktarı 2000-2015 (yıllık, m³)
CREATE TABLE stg.IlceTuketim_2000_2015 (
    Ilce NVARCHAR(50),
    Y2015 NVARCHAR(30), Y2014 NVARCHAR(30), Y2013 NVARCHAR(30), Y2012 NVARCHAR(30),
    Y2011 NVARCHAR(30), Y2010 NVARCHAR(30), Y2009 NVARCHAR(30), Y2008 NVARCHAR(30),
    Y2007 NVARCHAR(30), Y2006 NVARCHAR(30), Y2005 NVARCHAR(30), Y2004 NVARCHAR(30),
    Y2003 NVARCHAR(30), Y2002 NVARCHAR(30), Y2001 NVARCHAR(30), Y2000 NVARCHAR(30)
);

-- İSKİ: İlçe Bazında Su Tüketim Miktarı 2015-2022 (yıllık, m³)
CREATE TABLE stg.IlceTuketim_2015_2022 (
    Ilce NVARCHAR(50),
    Y2022 NVARCHAR(30), Y2021 NVARCHAR(30), Y2020 NVARCHAR(30), Y2019 NVARCHAR(30),
    Y2018 NVARCHAR(30), Y2017 NVARCHAR(30), Y2016 NVARCHAR(30), Y2015 NVARCHAR(30)
);

-- İSKİ: İlçe Bazında Su Tüketim Miktarı 2023 (aylık, m³)
CREATE TABLE stg.IlceTuketim_2023 (
    Ilce NVARCHAR(50),
    M01 NVARCHAR(30), M02 NVARCHAR(30), M03 NVARCHAR(30), M04 NVARCHAR(30),
    M05 NVARCHAR(30), M06 NVARCHAR(30), M07 NVARCHAR(30), M08 NVARCHAR(30),
    M09 NVARCHAR(30), M10 NVARCHAR(30), M11 NVARCHAR(30), M12 NVARCHAR(30),
    Aciklama NVARCHAR(50)
);

-- İSKİ: İstanbul'a Verilen Temiz Su Miktarları (aylık)
-- 2009-2019: bin m³, 2020 ve sonrası: m³
CREATE TABLE stg.TemizSuVerilen (
    Ay NVARCHAR(20),
    Y2009 NVARCHAR(30), Y2010 NVARCHAR(30), Y2011 NVARCHAR(30), Y2012 NVARCHAR(30),
    Y2013 NVARCHAR(30), Y2014 NVARCHAR(30), Y2015 NVARCHAR(30), Y2016 NVARCHAR(30),
    Y2017 NVARCHAR(30), Y2018 NVARCHAR(30), Y2019 NVARCHAR(30), Y2020 NVARCHAR(30),
    Y2021 NVARCHAR(30), Y2022 NVARCHAR(30), Y2023 NVARCHAR(30), Y2024 NVARCHAR(30)
);
GO
