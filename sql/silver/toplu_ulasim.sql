-- Oturum 2 odevi | Gorev 2: tekrarsiz toplu ulasim tablosu (silver)
-- Dosya her calistiginda tablo silinir ve bastan kurulur; iki calistirma ayni tabloyu verir.
DROP TABLE IF EXISTS lake.silver.toplu_ulasim;

-- 1. Parca satirlar toplanir: yolculuk ve yolcu disindaki kolonlari ayni olan satirlar tek satir olur.
--    ::BIGINT toplami tablonun saklayabilecegi tam sayi turune cevirir.
CREATE TABLE lake.silver.toplu_ulasim
PARTITIONED BY (month(transition_date)) AS
SELECT * EXCLUDE (number_of_passage, number_of_passenger, _kaynak_dosya, _yukleme_zamani),
       sum(number_of_passage)::BIGINT AS number_of_passage,
       sum(number_of_passenger)::BIGINT AS number_of_passenger
FROM lake.bronze.toplu_ulasim
GROUP BY ALL;

-- 2. Tekrar gonderilen gunlerin toplamlari ikiye bolunur
UPDATE lake.silver.toplu_ulasim
SET number_of_passage = number_of_passage // 2,
    number_of_passenger = number_of_passenger // 2
WHERE transition_date IN (DATE '2024-01-10', DATE '2024-02-14');

-- Kontrol: dort carsambanin yolculugu
SELECT transition_date AS gun, sum(number_of_passage) AS yolculuk
FROM lake.silver.toplu_ulasim
WHERE transition_date IN (DATE '2024-01-03', DATE '2024-01-10', DATE '2024-02-07', DATE '2024-02-14')
GROUP BY ALL
ORDER BY gun;