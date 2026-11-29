-- Oturum 2 odevi | Gorev 1: trafik verisinin Ocak dosyasi bronze katmanina
DROP TABLE IF EXISTS lake.bronze.trafik;

CREATE TABLE lake.bronze.trafik
PARTITIONED BY (month(DATE_TIME)) AS
SELECT * EXCLUDE (filename),
       parse_filename(filename) AS _kaynak_dosya,
       now() AS _yukleme_zamani
FROM read_csv('veri/trafik_2024_01.csv.gz', filename = true);

-- Kontrol: satir sayisi
SELECT count(*) AS satir FROM lake.bronze.trafik;