-- ScamShield AI · إعداد قاعدة البيانات كاملاً — الصق هذا في Supabase > SQL Editor ثم Run (بدون أي تعديل)
-- ينشئ: الملفات الشخصية، الاشتراكات السنوية، الأجهزة، سجل الفحوصات، البلاغات، قاعدة التهديدات، الإعدادات

create table if not exists profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  locale text default 'ar',
  is_admin boolean default false,
  created_at timestamptz default now()
);

create table if not exists subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  plan text not null check (plan in ('free','premium','family')),
  status text not null default 'active' check (status in ('active','expired','cancelled')),
  starts_at timestamptz default now(),
  expires_at timestamptz,
  payment_ref text,
  created_at timestamptz default now()
);

create table if not exists devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text,
  platform text,
  last_seen timestamptz default now(),
  created_at timestamptz default now()
);

create table if not exists scan_log (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  kind text not null check (kind in ('link','message','apk','image')),
  risk_score int,
  verdict text,
  result jsonb,
  created_at timestamptz default now()
);

create table if not exists threat_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references auth.users(id) on delete set null,
  kind text not null check (kind in ('link','message','apk','image','call')),
  payload text,
  note text,
  status text not null default 'pending' check (status in ('pending','confirmed','rejected')),
  reviewed_by uuid references auth.users(id),
  created_at timestamptz default now()
);

create table if not exists threat_intel (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('domain','url','apk_sha256','app_name')),
  value text not null,
  risk int not null default 80,
  source text,
  verified boolean default false,
  first_seen timestamptz default now(),
  last_verified timestamptz default now(),
  unique(kind, value)
);

create table if not exists settings (key text primary key, value text);

-- ملف شخصي واشتراك مجاني تلقائياً عند التسجيل
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email) values (new.id, new.email)
    on conflict (id) do nothing;
  insert into public.subscriptions (user_id, plan, status) values (new.id, 'free', 'active');
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

-- دالة المدير
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select is_admin from public.profiles where id = auth.uid()), false);
$$;

-- الحماية على مستوى الصفوف (RLS)
alter table profiles enable row level security;
alter table subscriptions enable row level security;
alter table devices enable row level security;
alter table scan_log enable row level security;
alter table threat_reports enable row level security;
alter table threat_intel enable row level security;
alter table settings enable row level security;

drop policy if exists "own_profile" on profiles;
create policy "own_profile" on profiles for all to authenticated
  using (auth.uid() = id) with check (auth.uid() = id);

drop policy if exists "read_own_sub" on subscriptions;
create policy "read_own_sub" on subscriptions for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "own_devices" on devices;
create policy "own_devices" on devices for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "own_scans" on scan_log;
create policy "own_scans" on scan_log for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "create_reports" on threat_reports;
create policy "create_reports" on threat_reports for insert to authenticated with check (true);
drop policy if exists "own_reports" on threat_reports;
create policy "own_reports" on threat_reports for select to authenticated
  using (auth.uid() = reporter_id);
drop policy if exists "admin_reports" on threat_reports;
create policy "admin_reports" on threat_reports for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "read_intel" on threat_intel;
create policy "read_intel" on threat_intel for select to authenticated using (true);
drop policy if exists "admin_intel" on threat_intel;
create policy "admin_intel" on threat_intel for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "read_settings" on settings;
create policy "read_settings" on settings for select to authenticated using (true);
drop policy if exists "admin_settings" on settings;
create policy "admin_settings" on settings for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- تعيينك مديراً فوراً
update public.profiles set is_admin = true where email = 'menadlarbi10@gmail.com';
