-- ScamShield AI · المرحلة 6 — الصق هذا في Supabase > SQL Editor ثم Run (بدون أي تعديل)
-- ينشئ: جدول أكواد التفعيل + دالة التفعيل الآمنة + صلاحية المدير لقراءة الملفات الشخصية

create table if not exists activation_codes (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  plan text not null check (plan in ('premium','family')),
  note text,
  created_by uuid references auth.users(id),
  redeemed_by uuid references auth.users(id),
  redeemed_at timestamptz,
  created_at timestamptz default now()
);

alter table activation_codes enable row level security;

drop policy if exists "admin_codes" on activation_codes;
create policy "admin_codes" on activation_codes for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- المدير يقرأ الملفات الشخصية (لعرض بريد من استعمل الكود في لوحة الإدارة)
drop policy if exists "admin_read_profiles" on profiles;
create policy "admin_read_profiles" on profiles for select to authenticated
  using (public.is_admin());

-- دالة التفعيل: التحقق والترقية يتمان داخل قاعدة البيانات نفسها، لا يمكن التلاعب بهما من المتصفح
create or replace function public.redeem_code(p_code text)
returns json language plpgsql security definer set search_path = public as $$
declare
  c record;
  uid uuid := auth.uid();
  base timestamptz;
begin
  if uid is null then
    return json_build_object('ok', false, 'error', 'سجّل الدخول أولاً');
  end if;
  select * into c from activation_codes
    where lower(btrim(code)) = lower(btrim(p_code)) and redeemed_by is null
    limit 1;
  if not found then
    return json_build_object('ok', false, 'error', 'الكود غير صحيح أو مستعمل من قبل');
  end if;
  update activation_codes set redeemed_by = uid, redeemed_at = now() where id = c.id;
  select coalesce(max(expires_at), now()) into base
    from subscriptions
    where user_id = uid and plan = c.plan and status = 'active' and expires_at > now();
  if base < now() then base := now(); end if;
  insert into subscriptions (user_id, plan, status, starts_at, expires_at, payment_ref)
    values (uid, c.plan, 'active', base, base + interval '1 year', 'code:' || c.code);
  return json_build_object('ok', true, 'plan', c.plan, 'expires_at', base + interval '1 year');
end $$;

grant execute on function public.redeem_code(text) to authenticated;

-- ============ إضافات التحكم (لوحة الإدارة) ============

-- إصلاح: تعيين المدير تلقائياً حتى لو سجّل حسابه بعد تشغيل هذا الملف
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email) values (new.id, new.email) on conflict (id) do nothing;
  if new.email = 'menadlarbi10@gmail.com' then
    update public.profiles set is_admin = true where id = new.id;
  end if;
  insert into public.subscriptions (user_id, plan, status) values (new.id, 'free', 'active');
  return new;
end $$;

-- المدير يقرأ ويعدّل الاشتراكات (ترقية/تنزيل المستخدمين من اللوحة)
drop policy if exists "admin_subs" on subscriptions;
create policy "admin_subs" on subscriptions for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- المدير يرى سجل الفحوصات والأجهزة (إحصائيات لوحة التحكم)
drop policy if exists "admin_scanlog" on scan_log;
create policy "admin_scanlog" on scan_log for select to authenticated using (public.is_admin());
drop policy if exists "admin_devices" on devices;
create policy "admin_devices" on devices for select to authenticated using (public.is_admin());

-- إعدادات عامة للزوار (الأسعار فقط — لا أسرار هنا أبداً)
create table if not exists app_settings (key text primary key, value text);
alter table app_settings enable row level security;
drop policy if exists "read_app_settings" on app_settings;
create policy "read_app_settings" on app_settings for select using (true);
drop policy if exists "admin_app_settings" on app_settings;
create policy "admin_app_settings" on app_settings for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- إن كان حسابك منشأً مسبقاً، هذا يضبطك مديراً فوراً
update public.profiles set is_admin = true where email = 'menadlarbi10@gmail.com';
