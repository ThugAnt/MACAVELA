-- ============================================================
-- MACAVELA — nümunə (test) məlumatları
-- schema.sql işə salındıqdan sonra bunu da SQL Editor-də işə sal.
-- Təkrar işə salmaq təhlükəsizdir.
-- ============================================================

-- Demo bələdçi:  istifadəçi adı  demo
--                parol          demo1234
insert into public.guides (id, identifier, full_name, password_hash, role)
values (
  '11111111-1111-4111-8111-111111111111',
  'demo',
  'Demo Bələdçi',
  extensions.crypt('demo1234', extensions.gen_salt('bf')),
  'guide'
)
on conflict do nothing;

-- ------------------------------------------------------------
-- Mağazalar
-- ------------------------------------------------------------
insert into public.businesses
  (id, name, category, address, latitude, longitude, commission_percent, commission_label, description)
values
  ('22222222-2222-4222-8222-222222222201', 'Caspian Coffee House', 'kafe',
   'Nizami küç. 42, Bakı', 40.3720, 49.8370, 10.00, '10%',
   'Şəhərin mərkəzində səhər qəhvəsi və yerli şirniyyatlar.'),

  ('22222222-2222-4222-8222-222222222202', 'Old City Souvenirs', 'suvenir',
   'İçərişəhər, Böyük Qala 18, Bakı', 40.3660, 49.8350, 12.50, '12.5%',
   'Əl işi xalçalar, mis qablar və suvenirlər.'),

  ('22222222-2222-4222-8222-222222222203', 'Baku Carpet House', 'xalça',
   'Füzuli küç. 7, Bakı', 40.3770, 49.8470, 15.00, '15%',
   'Ənənəvi və müasir toxuculuq xalçaları.'),

  ('22222222-2222-4222-8222-222222222204', 'Nizami Street Restaurant', 'restoran',
   'Nizami küç. 90, Bakı', 40.3775, 49.8430, 8.00, '8%',
   'Milli mətbəx, axşam canlı musiqi.'),

  ('22222222-2222-4222-8222-222222222205', 'Flame Towers Gift Shop', 'suvenir',
   'Flame Towers, Bakı', 40.3580, 49.8270, 10.00, '10%',
   'Açıqcalar, maqnitlər və hədiyyəliklər.')
on conflict (id) do nothing;

-- ------------------------------------------------------------
-- Məhsullar
-- ------------------------------------------------------------
insert into public.business_products (id, business_id, name, description, price_qepik, sales_count)
values
  ('33333333-3333-4333-8333-333333333301', '22222222-2222-4222-8222-222222222201',
   'Azərbaycan qəhvəsi', 'Üçüncü nəsil yerli dənələrdən', 650, 240),
  ('33333333-3333-4333-8333-333333333302', '22222222-2222-4222-8222-222222222201',
   'Paxlava dəsti', '4 ədəd, şabalıd ilə', 900, 160),
  ('33333333-3333-4333-8333-333333333303', '22222222-2222-4222-8222-222222222202',
   'Əl işi mis qab', 'İçərişəhər ustaları', 4500, 35),
  ('33333333-3333-4333-8333-333333333304', '22222222-2222-4222-8222-222222222202',
   'Şəbəkəli yaylıq', 'Pambıq, əl naxışı', 1800, 90),
  ('33333333-3333-4333-8333-333333333305', '22222222-2222-4222-8222-222222222203',
   'İpək xalça 2x3', 'Şirvan toxuması', 78000, 12),
  ('33333333-3333-4333-8333-333333333306', '22222222-2222-4222-8222-222222222203',
   'Kiçik xatirə xalçası', '30x50 sm', 6500, 48),
  ('33333333-3333-4333-8333-333333333307', '22222222-2222-4222-8222-222222222204',
   'Qutab dəsti', '4 növ, 8 ədəd', 2200, 300),
  ('33333333-3333-4333-8333-333333333308', '22222222-2222-4222-8222-222222222204',
   'Səbz kabab', 'Quzu əti ilə', 3400, 210),
  ('33333333-3333-4333-8333-333333333309', '22222222-2222-4222-8222-222222222205',
   'Alov qüllələri maqneti', 'Metal, 3D', 800, 520),
  ('33333333-3333-4333-8333-333333333310', '22222222-2222-4222-8222-222222222205',
   'Bakı açıqcalar dəsti', '10 ədəd', 700, 410)
on conflict (id) do nothing;

-- ------------------------------------------------------------
-- Çeklər (müxtəlif statuslarda)
-- Qəpik: 250.00 AZN = 25000
-- ------------------------------------------------------------
insert into public.transactions
  (id, guide_id, business_id, status, gross_qepik, commission_percent_applied,
   commission_qepik, tourist_name, card_last8, reference, created_at)
values
  ('44444444-4444-4444-8444-444444444401', '11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222201', 'approved', 25000, 10.00, 2500,
   'Anna Müller', '12345678', 'CEK-DEMO-001', now() - interval '34 days'),

  ('44444444-4444-4444-8444-444444444402', '11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222202', 'approved', 12000, 12.50, 1500,
   'John Carter', '87654321', 'CEK-DEMO-002', now() - interval '21 days'),

  ('44444444-4444-4444-8444-444444444403', '11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222203', 'pending', 48000, 15.00, 7200,
   'Fatima Əliyeva', '11223344', 'CEK-DEMO-003', now() - interval '5 days'),

  ('44444444-4444-4444-8444-444444444404', '11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222204', 'paid', 30000, 8.00, 2400,
   'Marco Rossi', '55667788', 'CEK-DEMO-004', now() - interval '62 days'),

  ('44444444-4444-4444-8444-444444444405', '11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222205', 'rejected', 9000, 10.00, 900,
   'Leyla Həsənova', '99887766', 'CEK-DEMO-005', now() - interval '12 days'),

  ('44444444-4444-4444-8444-444444444406', '11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222201', 'draft', 6000, null, null,
   '', '', '', now() - interval '2 hours')
on conflict (id) do nothing;

-- Çek sətirləri (məhsullar)
insert into public.transaction_items (transaction_id, name, quantity, unit_price_qepik)
values
  ('44444444-4444-4444-8444-444444444401', 'Azərbaycan qəhvəsi', 2, 650),
  ('44444444-4444-4444-8444-444444444401', 'Paxlava dəsti', 1, 900),
  ('44444444-4444-4444-8444-444444444402', 'Şəbəkəli yaylıq', 1, 1800),
  ('44444444-4444-4444-8444-444444444403', 'İpək xalça 2x3', 1, 78000),
  ('44444444-4444-4444-8444-444444444404', 'Qutab dəsti', 2, 2200),
  ('44444444-4444-4444-8444-444444444404', 'Səbz kabab', 2, 3400)
on conflict do nothing;
