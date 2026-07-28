-- Legacy local/staging commerce fixtures (same IDs as database/seed.ts).
-- Production retires these via 022_retire_commerce_demo_seed.sql.
-- Prefer `npm run db:seed` for local demo data going forward.
INSERT INTO businesses(id,legal_name,public_name,verification_state,category,city,address,description,timezone)
VALUES
  ('10000000-0000-4000-8000-000000000001','Yuyuan Cloud Hospitality Co.','Чайный дом Юйюань','APPROVED','Кафе','Шанхай','上海市黄浦区方浜中路265号','Спокойный чайный дом рядом с садом Юйюань.','Asia/Shanghai'),
  ('10000000-0000-4000-8000-000000000002','Shanghai Aurora Wellness Co.','Aurora Wellness','APPROVED','Клиники','Шанхай','上海市静安区示例路88号','Спа и wellness в Цзинъане.','Asia/Shanghai')
ON CONFLICT(id) DO UPDATE SET
  public_name=excluded.public_name,
  category=coalesce(nullif(businesses.category,''), excluded.category),
  city=coalesce(nullif(businesses.city,''), excluded.city),
  address=coalesce(nullif(businesses.address,''), excluded.address),
  description=coalesce(nullif(businesses.description,''), excluded.description),
  timezone=coalesce(businesses.timezone, excluded.timezone),
  verification_state=excluded.verification_state;

UPDATE businesses SET
  category = coalesce(nullif(category,''), 'Кафе'),
  city = coalesce(nullif(city,''), 'Шанхай'),
  address = coalesce(nullif(address,''), '上海市黄浦区方浜中路265号'),
  description = coalesce(nullif(description,''), 'Спокойный чайный дом рядом с садом Юйюань.'),
  timezone = coalesce(timezone, 'Asia/Shanghai')
WHERE id = '10000000-0000-4000-8000-000000000001';

UPDATE businesses SET
  category = coalesce(nullif(category,''), 'Клиники'),
  city = coalesce(nullif(city,''), 'Шанхай'),
  address = coalesce(nullif(address,''), '上海市静安区示例路88号'),
  description = coalesce(nullif(description,''), 'Спа и wellness в Цзинъане.'),
  timezone = coalesce(timezone, 'Asia/Shanghai')
WHERE id = '10000000-0000-4000-8000-000000000002';

INSERT INTO business_catalogs(id,business_id,kind,title,description,status)
VALUES (
  'a1000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  'MENU',
  '{"ru":"Меню чайного дома","en":"Tea house menu","zh-Hans":"茶馆菜单"}',
  '{"ru":"Классические чаи и закуски","en":"Classic teas and light bites"}',
  'PUBLISHED'
)
ON CONFLICT(id) DO UPDATE SET status='PUBLISHED', title=excluded.title;

INSERT INTO catalog_sections(id,catalog_id,title,sort_order) VALUES
  ('a2000000-0000-4000-8000-000000000001','a1000000-0000-4000-8000-000000000001','{"ru":"Чай","en":"Tea","zh-Hans":"茶"}',0),
  ('a2000000-0000-4000-8000-000000000002','a1000000-0000-4000-8000-000000000001','{"ru":"Закуски","en":"Snacks","zh-Hans":"小吃"}',1)
ON CONFLICT(id) DO NOTHING;

INSERT INTO catalog_items(id,section_id,title,description,price_minor,currency,sort_order) VALUES
  ('a3000000-0000-4000-8000-000000000001','a2000000-0000-4000-8000-000000000001','{"ru":"Лунцзин","en":"Longjing","zh-Hans":"龙井"}','{"ru":"Зелёный чай","en":"Green tea"}',6800,'CNY',0),
  ('a3000000-0000-4000-8000-000000000002','a2000000-0000-4000-8000-000000000001','{"ru":"Да хун пао","en":"Da Hong Pao","zh-Hans":"大红袍"}','{}',9800,'CNY',1),
  ('a3000000-0000-4000-8000-000000000003','a2000000-0000-4000-8000-000000000002','{"ru":"Печенье к чаю","en":"Tea cookies","zh-Hans":"茶点"}','{}',2800,'CNY',0)
ON CONFLICT(id) DO NOTHING;
