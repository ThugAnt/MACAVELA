-- `businesses.category` üzərindəki köhnə yoxlama qaydasını silir.
-- Qayda `pub` və `cafe` növlərini qəbul etmirdi, ona görə belə mağazalar
-- xəritəyə əlavə olunmurdu.
--
-- Bu faylı Supabase paneldə "SQL Editor" bölməsində bir dəfə işə salın.
-- Tətbiq bu qayda olmadan da işləyir (növ açıqlamada saxlanılır).

alter table public.businesses drop constraint if exists businesses_category_check;
