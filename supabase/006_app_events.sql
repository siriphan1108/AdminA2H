-- =====================================================================
-- สถิติการใช้งานแอป: การเข้าชมโครงการ / การค้นหา
-- → กราฟ "ภาพรวมการใช้งาน" (หน้าหลัก) และ "ยอดเข้าชม" (รายงาน) ในเว็บแอดมิน
-- รันใน Supabase › SQL Editor ครั้งเดียว (รันซ้ำได้)
-- =====================================================================

create table if not exists public.app_events (
  id          bigint generated always as identity primary key,
  type        text not null check (type in ('view', 'search')),
  project_id  uuid references public.projects(id) on delete set null,
  query       text check (query is null or char_length(query) <= 200),
  user_id     uuid default auth.uid(),
  created_at  timestamptz not null default now()
);

create index if not exists app_events_created_at_idx
  on public.app_events (created_at);

alter table public.app_events enable row level security;

-- แอป (ทั้งผู้เยี่ยมชมและสมาชิก) บันทึกเหตุการณ์ได้ แต่อ่านไม่ได้
drop policy if exists app_events_insert on public.app_events;
create policy app_events_insert on public.app_events
  for insert to anon, authenticated
  with check (user_id is null or user_id = auth.uid());

-- แอดมินอ่านได้ (ใช้กับ realtime)
drop policy if exists app_events_admin_read on public.app_events;
create policy app_events_admin_read on public.app_events
  for select using (public.is_admin());

-- ยอดรายวัน (นับตามเวลาไทย) — แอดมินเท่านั้น
create or replace function public.app_event_daily(p_from date, p_to date)
returns table (day date, views bigint, searches bigint)
language plpgsql
stable
security definer
set search_path to ''
as $$
begin
  if not public.is_admin() then
    raise exception 'เฉพาะผู้ดูแลระบบเท่านั้น';
  end if;
  return query
    select (e.created_at at time zone 'Asia/Bangkok')::date as day,
           count(*) filter (where e.type = 'view')   as views,
           count(*) filter (where e.type = 'search') as searches
      from public.app_events e
     where (e.created_at at time zone 'Asia/Bangkok')::date between p_from and p_to
     group by 1
     order by 1;
end $$;

revoke all on function public.app_event_daily(date, date) from public, anon;
grant execute on function public.app_event_daily(date, date) to authenticated;

-- Realtime: มีคนเข้าชม/ค้นหา → กราฟในเว็บแอดมินอัปเดตเอง
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public'
       and tablename = 'app_events'
  ) then
    alter publication supabase_realtime add table public.app_events;
  end if;
end $$;
