-- Legacy bookable fixtures for demo businesses (see 012).
-- Production retires these via 022_retire_commerce_demo_seed.sql.
-- Prefer `npm run db:seed` for local demo data going forward.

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
SELECT location_id, weekday, '09:00', '21:00'
FROM (VALUES
  ('20000000-0000-4000-8000-000000000001'::uuid),
  ('20000000-0000-4000-8000-000000000002'::uuid),
  ('20000000-0000-4000-8000-000000000003'::uuid)
) locations(location_id)
CROSS JOIN generate_series(0, 6) AS weekday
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
