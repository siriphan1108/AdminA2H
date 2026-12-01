-- =====================================================================
-- ตั้งเวลาโพสต์โครงการ + ฉบับร่าง
-- รันใน Supabase › SQL Editor ครั้งเดียว (รันซ้ำได้)
--
-- visibility:
--   'published' = แสดงในแอป
--   'draft'     = ฉบับร่าง (แอดมินเห็นคนเดียว)
--   'scheduled' = ตั้งเวลาไว้ ระบบจะเปลี่ยนเป็น 'published' เองเมื่อถึง publish_at
--
-- แอปลูกค้าดึงเฉพาะ visibility = 'published' อยู่แล้ว จึงไม่เห็นโครงการที่ตั้งเวลาไว้
-- พอถึงเวลา งานอัตโนมัติ (pg_cron) จะเปลี่ยนเป็น published → แอปอัปเดตทันที (Realtime)
-- และส่งแจ้งเตือน "มีโครงการมาใหม่!" (Webhook เดิมของ notify-new-project)
-- =====================================================================

-- 1) คอลัมน์เวลาโพสต์
alter table public.projects
  add column if not exists publish_at timestamptz;

-- 2) ให้ visibility รับค่า 'scheduled' ได้ (ลบ check เดิมที่เกี่ยวกับ visibility ถ้ามี)
do $$
declare
  c record;
begin
  for c in
    select con.conname
      from pg_constraint con
     where con.conrelid = 'public.projects'::regclass
       and con.contype = 'c'
       and pg_get_constraintdef(con.oid) ilike '%visibility%'
  loop
    execute format('alter table public.projects drop constraint %I', c.conname);
  end loop;
end $$;

alter table public.projects
  add constraint projects_visibility_check
  check (visibility in ('published', 'draft', 'scheduled'));

-- 3) เผยแพร่โครงการที่ถึงเวลาแล้ว
create or replace function public.publish_scheduled_projects()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  n integer;
begin
  update projects
     set visibility = 'published',
         publish_at = null
   where visibility = 'scheduled'
     and publish_at is not null
     and publish_at <= now();
  get diagnostics n = row_count;
  return n;
end $$;

revoke all on function public.publish_scheduled_projects() from public, anon, authenticated;

-- 4) งานอัตโนมัติ: เช็กทุก 1 นาที
--    (ถ้าบรรทัดนี้ error ให้เปิด Database › Extensions › pg_cron ก่อน แล้วรันใหม่)
create extension if not exists pg_cron;

select cron.unschedule(jobid)
  from cron.job
 where jobname = 'publish-scheduled-projects';

select cron.schedule(
  'publish-scheduled-projects',
  '* * * * *',
  $$select public.publish_scheduled_projects();$$
);

-- เช็กผล: ควรเห็นงาน publish-scheduled-projects 1 แถว
select jobname, schedule, active from cron.job
 where jobname = 'publish-scheduled-projects';
