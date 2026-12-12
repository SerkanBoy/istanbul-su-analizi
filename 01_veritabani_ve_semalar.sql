/* 01_veritabani_ve_semalar.sql
   IstanbulSuDB veritabanı ve şemalar
     stg  : kaynak dosyalardan gelen ham veri
     dim  : boyut tabloları
     fact : temizlenmiş olgu tabloları
     rpt  : raporlama (Power BI) view'ları */

USE master;
GO

IF DB_ID(N'IstanbulSuDB') IS NULL
    CREATE DATABASE IstanbulSuDB;
GO

USE IstanbulSuDB;
GO

IF SCHEMA_ID(N'stg')  IS NULL EXEC(N'CREATE SCHEMA stg');
IF SCHEMA_ID(N'dim')  IS NULL EXEC(N'CREATE SCHEMA dim');
IF SCHEMA_ID(N'fact') IS NULL EXEC(N'CREATE SCHEMA fact');
IF SCHEMA_ID(N'rpt')  IS NULL EXEC(N'CREATE SCHEMA rpt');
GO
