import { pool } from "./pool.js";

const categories = [
  ["food", "Еда", "餐饮", "Food"], ["cafe", "Кафе", "咖啡馆", "Café"],
  ["hotel", "Отели", "酒店", "Hotel"], ["attraction", "Достопримечательности", "景点", "Attraction"],
  ["health", "Здоровье", "医疗", "Health"], ["shopping", "Магазины", "购物", "Shopping"],
  ["transport", "Транспорт", "交通", "Transport"]
];
for (const category of categories) {
  await pool.query(
    `INSERT INTO categories(slug,name_ru,name_zh,name_en) VALUES($1,$2,$3,$4)
     ON CONFLICT(slug) DO UPDATE SET name_ru=excluded.name_ru`,
    category
  );
}
const places = [
  ["豫园云茶馆","Чайный дом «Облака Юйюань»","Yuyuan Cloud Tea House","上海市黄浦区虚构路18号","Шанхай, Хуанпу, Вымышленная улица, 18",31.2272,121.4921,"上海","黄浦","yuyuan cloud tea чайный дом yun cha"],
  ["北辰烤鸭","Ресторан «Северная звезда»","North Star Roast Duck","北京市东城区示例街28号","Пекин, Дунчэн, Примерная улица, 28",39.9139,116.4125,"北京","东城","beichen roast duck пекинская утка"],
  ["鹏城海风咖啡","Кафе «Морской ветер»","Sea Breeze Café","深圳市南山区测试路9号","Шэньчжэнь, Наньшань, Тестовая улица, 9",22.5333,113.9304,"深圳","南山","pengcheng sea breeze cafe кофе"],
  ["花城安康诊所","Клиника «Анкан»","Ankang Clinic","广州市天河区样例路6号","Гуанчжоу, Тяньхэ, Образцовая улица, 6",23.1291,113.2644,"广州","天河","huacheng ankang clinic клиника"],
  ["锦城竹院","Бамбуковый двор «Цзиньчэн»","Jincheng Bamboo Courtyard","成都市锦江区演示巷3号","Чэнду, Цзиньцзян, Демонстрационный переулок, 3",30.5728,104.0668,"成都","锦江","jincheng bamboo courtyard бамбуковый двор"]
];
for (const p of places) {
  await pool.query(
    `INSERT INTO places(name_zh,name_ru,name_en,address_zh,address_ru,latitude,longitude,province,city,district,
      publication_state,verification_state,search_text)
     VALUES($1,$2,$3,$4,$5,$6,$7,$8,$8,$9,'PUBLISHED','APPROVED',$10)
     ON CONFLICT DO NOTHING`,
    p
  );
}
await pool.query(
  `INSERT INTO users(id,email,display_name,email_verified_at)
   VALUES(
     '00000000-0000-4000-8000-000000000001',
     'cognito-seed-placeholder@example.invalid',
     'Cognito seed placeholder',
     now()
   )
   ON CONFLICT(id) DO NOTHING`
);
await pool.query(`
  -- Local/dev only. Production migration 022 marks these DELETED; do not run seed against prod.
  INSERT INTO businesses(id,legal_name,public_name,status,verification_state,category,city,address,description,timezone)
  VALUES
    ('10000000-0000-4000-8000-000000000001','Yuyuan Cloud Hospitality Co.','Чайный дом Юйюань','ACTIVE','APPROVED','Кафе','Шанхай','上海市黄浦区方浜中路265号','Спокойный чайный дом рядом с садом Юйюань.','Asia/Shanghai'),
    ('10000000-0000-4000-8000-000000000002','Shanghai Aurora Wellness Co.','Aurora Wellness','ACTIVE','APPROVED','Клиники','Шанхай','上海市静安区示例路88号','Спа и wellness в Цзинъане.','Asia/Shanghai')
  ON CONFLICT(id) DO UPDATE SET
    public_name=excluded.public_name,
    status='ACTIVE',
    verification_state=excluded.verification_state,
    category=excluded.category,
    city=excluded.city,
    address=excluded.address,
    description=excluded.description;

  UPDATE users SET role='BUSINESS_OWNER' WHERE id='00000000-0000-4000-8000-000000000001';
  INSERT INTO business_memberships(business_id,user_id,role,invitation_state)
  VALUES
    ('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','BUSINESS_OWNER','ACCEPTED'),
    ('10000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001','BUSINESS_OWNER','ACCEPTED')
  ON CONFLICT DO NOTHING;

  INSERT INTO business_locations(id,business_id,name,address,capacity,slot_interval_minutes)
  VALUES
    ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','Юйюань · Главный зал','上海市黄浦区方浜中路265号',40,30),
    ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001','Юйюань · Сад','上海市黄浦区方浜中路267号',18,30),
    ('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000002','Aurora · Jing’an','上海市静安区示例路88号',12,30)
  ON CONFLICT(id) DO NOTHING;

  INSERT INTO services(id,business_id,name,description,duration_minutes,price_minor,currency,maximum_participants,requires_staff)
  VALUES
    ('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','{"ru":"Чайная церемония","en":"Tea ceremony","zh-Hans":"茶道体验"}','{"ru":"Традиционная церемония"}',60,16800,'CNY',8,false),
    ('30000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001','{"ru":"Столик в чайном доме","en":"Tea house table","zh-Hans":"茶馆订座"}','{}',90,0,'CNY',12,false),
    ('30000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000002','{"ru":"Массаж 60 минут","en":"60-minute massage","zh-Hans":"60分钟按摩"}','{}',60,39800,'CNY',1,true)
  ON CONFLICT(id) DO NOTHING;

  INSERT INTO service_locations(service_id,location_id) VALUES
    ('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001'),
    ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001'),
    ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002'),
    ('30000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000003')
  ON CONFLICT DO NOTHING;

  INSERT INTO staff_members(id,business_id,location_id,display_name,role)
  VALUES('40000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000003','Линь','STAFF')
  ON CONFLICT(id) DO NOTHING;
  INSERT INTO service_staff(service_id,staff_id)
  VALUES('30000000-0000-4000-8000-000000000003','40000000-0000-4000-8000-000000000001')
  ON CONFLICT DO NOTHING;

  INSERT INTO business_schedules(location_id,weekday,opens_at,closes_at)
  SELECT location_id,weekday,'09:00','21:00'
  FROM (VALUES
    ('20000000-0000-4000-8000-000000000001'::uuid),
    ('20000000-0000-4000-8000-000000000002'::uuid),
    ('20000000-0000-4000-8000-000000000003'::uuid)
  ) locations(location_id) CROSS JOIN generate_series(0,6) weekday
  ON CONFLICT DO NOTHING;

  INSERT INTO coupons(id,business_id,title,description,type,status,discount_percentage,discount_minor,currency,
    minimum_spend_minor,per_customer_limit,starts_at,expires_at,requires_claim,active)
  VALUES
    ('50000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','{"ru":"−20% на чайную церемонию","en":"20% off tea ceremony"}','{}','PERCENTAGE_DISCOUNT','ACTIVE',20,null,'CNY',10000,1,now()-interval '1 day',now()+interval '30 days',true,true),
    ('50000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','{"ru":"Скидка ¥50","en":"¥50 off"}','{}','FIXED_AMOUNT_DISCOUNT','ACTIVE',null,5000,'CNY',30000,2,now()-interval '1 day',now()+interval '14 days',false,true),
    ('50000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000001','{"ru":"Летнее предложение","en":"Summer offer"}','{}','PERCENTAGE_DISCOUNT','EXPIRED',10,null,'CNY',0,1,now()-interval '60 days',now()-interval '30 days',false,false)
  ON CONFLICT(id) DO UPDATE SET
    status=excluded.status,
    active=excluded.active,
    starts_at=excluded.starts_at,
    expires_at=excluded.expires_at,
    title=excluded.title;

  INSERT INTO bookings(id,customer_id,business_id,location_id,service_id,starts_at,ends_at,timezone,
    party_size,customer_name,language_preference,status,confirmation_code,subtotal_minor,discount_minor,total_minor,currency,idempotency_key)
  VALUES
    ('60000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001',date_trunc('day',now()+interval '2 days')+interval '10 hours',date_trunc('day',now()+interval '2 days')+interval '11 hours','Asia/Shanghai',2,'Demo Traveler','ru','CONFIRMED','AT-DEMO001',33600,0,33600,'CNY','seed-upcoming'),
    ('60000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000002',now()-interval '10 days',now()-interval '10 days'+interval '90 minutes','Asia/Shanghai',3,'Demo Traveler','ru','COMPLETED','AT-DEMO002',0,0,0,'CNY','seed-completed')
  ON CONFLICT(id) DO NOTHING;

  INSERT INTO conversations(id,business_id,location_id,customer_id,booking_id,subject,category,status,last_message_at)
  VALUES('70000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','60000000-0000-4000-8000-000000000001','Можно прийти раньше?','BOOKING_QUESTION','AWAITING_BUSINESS',now())
  ON CONFLICT(id) DO NOTHING;
  INSERT INTO messages(id,conversation_id,sender_id,sender_role,body,client_message_id)
  VALUES('80000000-0000-4000-8000-000000000001','70000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','CUSTOMER','Здравствуйте! Можно прийти на 15 минут раньше?','seed-message-1')
  ON CONFLICT(id) DO NOTHING;

  INSERT INTO notifications(id,recipient_user_id,recipient_role,business_id,type,localization_key,title,body,deduplication_key)
  VALUES
    ('90000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','BUSINESS_OWNER','10000000-0000-4000-8000-000000000001','NEW_BOOKING_RECEIVED','notifications.new_booking_received','Новое бронирование','AT-DEMO001 ожидает внимания','seed-notification-1'),
    ('90000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001','BUSINESS_OWNER','10000000-0000-4000-8000-000000000001','UNREAD_CUSTOMER_MESSAGE','notifications.unread_customer_message','Новое сообщение','Клиент задал вопрос о бронировании','seed-notification-2')
  ON CONFLICT(id) DO NOTHING;
`);

// Sample published menu for tea house (works without OpenAI).
await pool.query(`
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
`);
console.log(
  "Seed complete. Authentication users must be created in the Cognito user pool.",
);
await pool.end();
