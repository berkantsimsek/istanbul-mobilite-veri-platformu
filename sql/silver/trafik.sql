.pager off
-- Oturum 4 odevi | Trafik silver tablosu: Ocak'in backfill'i ve API'nin iki gunu
-- Calistirma: DuckDB'de .read sql/silver/trafik.sql
-- Dosya kendi basina calisir: kullandigi gorunumu ve tabloyu kendisi tanimlar.
-- Dosya ikinci kez calistiginda tablo degismez: satir sayisi, arac toplami ve snapshot sayisi ayni kalir.
-- Dosya lake.silver.trafik tablosunu silmez; tablo yoksa kurar.

-- Adim 1: API yanitlarinin tipli gorunumu. 1 Subat ve 2 Subat klasorlerinin butun dosyalarini okur.
CREATE OR REPLACE VIEW trafik_api AS
SELECT r.DATE_TIME::TIMESTAMP AS DATE_TIME,
       r.GEOHASH,
       r.LATITUDE::DOUBLE AS LATITUDE,
       r.LONGITUDE::DOUBLE AS LONGITUDE,
       r.MINIMUM_SPEED::BIGINT AS MINIMUM_SPEED,
       r.MAXIMUM_SPEED::BIGINT AS MAXIMUM_SPEED,
       r.AVERAGE_SPEED::BIGINT AS AVERAGE_SPEED,
       r.NUMBER_OF_VEHICLES::BIGINT AS NUMBER_OF_VEHICLES,
       parse_filename(filename) AS _kaynak_dosya,
       strptime(left(parse_filename(filename), 16), '%Y-%m-%dT%H-%M') AS _cekim_zamani
FROM (SELECT unnest(result.records) AS r, filename
      FROM read_json(['veri/api/trafik_1_subat/*.json',
                      'veri/api/trafik_2_subat/*.json'], filename = true));

-- Adim 2: silver trafik tablosu. Yoksa kurulur.
CREATE TABLE IF NOT EXISTS lake.silver.trafik (
    DATE_TIME TIMESTAMP,
    GEOHASH VARCHAR,
    LATITUDE DOUBLE,
    LONGITUDE DOUBLE,
    MINIMUM_SPEED BIGINT,
    MAXIMUM_SPEED BIGINT,
    AVERAGE_SPEED BIGINT,
    NUMBER_OF_VEHICLES BIGINT,
    _kaynak_dosya VARCHAR,
    _cekim_zamani TIMESTAMP)
PARTITIONED BY (month(DATE_TIME));

-- Adim 3: Ocak'in backfill'i. Bronze tablosunun Ocak satirlari MERGE ile gelir.
MERGE INTO lake.silver.trafik AS h
USING (
    SELECT * EXCLUDE (_yukleme_zamani, sira)
    FROM (
        SELECT *,
               _yukleme_zamani::TIMESTAMP AS _cekim_zamani,
               row_number() OVER (PARTITION BY DATE_TIME, GEOHASH
                                  ORDER BY _yukleme_zamani DESC) AS sira
        FROM lake.bronze.trafik
        WHERE _kaynak_dosya = 'trafik_2024_01.csv.gz')
    WHERE sira = 1
) AS k
ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH
WHEN MATCHED AND k._cekim_zamani > h._cekim_zamani THEN UPDATE BY NAME
WHEN NOT MATCHED THEN INSERT BY NAME;

-- Adim 4: API kayitlari MERGE ile gelir.
MERGE INTO lake.silver.trafik AS h
USING (
    SELECT * EXCLUDE (sira)
    FROM (
        SELECT *,
               row_number() OVER (PARTITION BY DATE_TIME, GEOHASH
                                  ORDER BY _cekim_zamani DESC) AS sira
        FROM trafik_api)
    WHERE sira = 1
) AS k
ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH
WHEN MATCHED AND k._cekim_zamani > h._cekim_zamani THEN UPDATE BY NAME
WHEN NOT MATCHED THEN INSERT BY NAME;

-- Adim 5: kontrol. Donemlere gore satir ve arac sayisi; snapshot sayisi.
SELECT CASE WHEN DATE_TIME < TIMESTAMP '2024-02-01' THEN 'Ocak'
            ELSE day(DATE_TIME) || ' Şubat' END AS donem,
       count(*) AS satir,
       sum(NUMBER_OF_VEHICLES) AS arac
FROM lake.silver.trafik
GROUP BY ALL
ORDER BY min(DATE_TIME);

SELECT count(*) AS snapshot FROM iceberg_snapshots('lake.silver.trafik');