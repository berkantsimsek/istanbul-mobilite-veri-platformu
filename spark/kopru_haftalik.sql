-- Oturum 6 | Odev: bir hafta oncekiyle karsilastirma
-- Bu dosyayi siz dolduruyorsunuz. Calistirma, terminalde depo kokunden:
--   bash oturumlar/06/spark.sh -f spark/kopru_haftalik.sql
-- Dosya kendi basina calisir: ikinci kez calistiginda ayni tabloyu verir.

-- Adim 1. lake.gold.kopru_haftalik tablosu
-- Kaynak: lake.gold.kopru_saatlik. Her kopru, gun ve saat icin bir satir.
-- 7 gun onceki satiri olmayan satirlar tabloya girmez.
CREATE OR REPLACE TABLE lake.gold.kopru_haftalik
USING iceberg
AS
SELECT b.kopru, b.tarih, b.saat, b.ort_arac,
       g.ort_arac AS gecen_hafta,
       round(b.ort_arac - g.ort_arac, 1) AS fark
FROM lake.gold.kopru_saatlik b
JOIN lake.gold.kopru_saatlik g
  ON b.kopru = g.kopru
 AND b.saat = g.saat
 AND g.tarih = date_sub(b.tarih, 7);

-- Adim 2. Bakim ekibinin sorusu: gece 03.00'te trafigi haftadan haftaya en cok oynayan kopru
SELECT kopru, round(avg(abs(fark)), 1) AS ort_oynama
FROM lake.gold.kopru_haftalik
WHERE saat = 3
GROUP BY kopru
ORDER BY ort_oynama DESC;

-- Performans notu. Her sorunun altindaki Cevap satirini doldurun; satirlar -- ile baslar.
-- 1. Spark Adim 1'deki join icin hangi stratejiyi secti? Planin hangi satirinda gordunuz, neden bu stratejiyi secti?
-- Cevap: Spark BroadcastHashJoin secti. EXPLAIN planinda "BroadcastHashJoin [kopru, saat, date_sub(tarih, 7)], [kopru, saat, tarih], Inner, BuildRight"
-- satirinda ve altindaki BroadcastExchange satirinda gordum. Birlestirilen gold tablosu (kopru_saatlik) tek dosya ve yaklasik 206,7 KB,
-- yani cok kucuk. Spark kucuk tabloyu tum islemcilere yayinlayip (broadcast) iki tarafi karistirmadan (shuffle) birlestirebildigi icin
-- SortMergeJoin yerine bunu secti.
-- 2. lake.gold.kopru_haftalik kac dosyadan olusuyor? Bu tabloya partition ekler miydiniz? Neden?
-- Cevap: Tablo 1 dosyadan olusuyor, dosya ortalama 259,9 KB. Partition eklemezdim. Tablo 37 bin satirlik ve zaten tek kucuk dosya;
-- partition eklenirse bu dosya parcalara bolunur ve her biri cok kucuk olan bir suru dosya olusur. Kucuk dosyalar sorguyu hizlandirmaz,
-- metadata ve dosya acma maliyetini arttirir (Uygulama 4'un sonucu da partition'in kucuk tabloda dosya sayisini sisirdigini gosterdi).
-- 3. Adim 2'nin sonucuna gore bakim ekibi gecen haftanin gece trafigine hangi koprude en az guvenebilir?
-- Cevap: Yavuz Sultan Selim Koprusu. Gece 03.00'te haftadan haftaya ortalama 13,1 arac oynuyor, bu en yuksek oynama;
-- Galata Koprusu en tutarli (4,5).