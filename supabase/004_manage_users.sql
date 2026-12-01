-- =====================================================================
-- หน้า "จัดการผู้ใช้งาน" ในเว็บแอดมิน: ดู / แก้ไข / ระงับ / ลบบัญชี
-- รันใน Supabase › SQL Editor ครั้งเดียว (รันซ้ำได้)
-- =====================================================================

-- 1) สถานะบัญชี: active = ใช้งาน, suspended = ระงับใช้งาน
alter table public.profiles
  add column if not exists status text not null default 'active';
alter table public.profiles drop constraint if exists profiles_status_check;
alter table public.profiles add constraint profiles_status_check
  check (status in ('active', 'suspended'));

-- 2) แอดมินแก้ชื่อ / เบอร์ / สถานะของผู้ใช้คนอื่นได้
drop policy if exists profiles_admin_update on public.profiles;
create policy profiles_admin_update on public.profiles
  for update using (public.is_admin()) with check (public.is_admin());

-- 3) กันผู้ใช้แก้ role / email / id ของตัวเอง และกันลูกค้าปลดระงับตัวเอง
create or replace function public.protect_profile_columns()
returns trigger
language plpgsql
set search_path to ''
as $$
begin
  if current_user in ('authenticated', 'anon') then
    if new.role  is distinct from old.role
    or new.email is distinct from old.email
    or new.id    is distinct from old.id then
      raise exception 'ไม่มีสิทธิ์แก้ไขสิทธิ์ผู้ใช้หรืออีเมลโดยตรง';
    end if;
    if new.status is distinct from old.status and not public.is_admin() then
      raise exception 'เฉพาะผู้ดูแลระบบเท่านั้นที่เปลี่ยนสถานะบัญชีได้';
    end if;
  end if;
  return new;
end $$;

-- 4) ลบบัญชีผู้ใช้ (ลบออกจากระบบล็อกอินด้วย) — แอดมินเท่านั้น
--    ลบบัญชีผู้ดูแลระบบไม่ได้ ต้องถอดสิทธิ์ก่อน
create or replace function public.admin_delete_user(p_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  target_role text;
begin
  if not public.is_admin() then
    raise exception 'เฉพาะผู้ดูแลระบบเท่านั้นที่ทำรายการนี้ได้';
  end if;
  if p_id = auth.uid() then
    raise exception 'ลบบัญชีของตัวเองไม่ได้';
  end if;
  select role into target_role from public.profiles where id = p_id;
  if target_role in ('admin', 'owner') then
    raise exception 'ลบบัญชีผู้ดูแลระบบไม่ได้ — ถอดสิทธิ์ผู้ดูแลก่อน';
  end if;
  delete from public.favorites where user_id = p_id;
  delete from public.profiles where id = p_id;
  delete from auth.users where id = p_id;
end $$;

revoke all on function public.admin_delete_user(uuid) from public, anon;
grant execute on function public.admin_delete_user(uuid) to authenticated;

-- 5) Realtime: มีคนสมัคร / แก้โปรไฟล์ → เว็บแอดมินอัปเดตเอง
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public'
       and tablename = 'profiles'
  ) then
    alter publication supabase_realtime add table public.profiles;
  end if;
end $$;
