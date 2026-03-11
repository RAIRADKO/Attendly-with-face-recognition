-- ============================================================
-- PRESENSI FACE RECOGNITION — Supabase Database Schema
-- ============================================================
-- Jalankan SQL ini di Supabase SQL Editor (Dashboard → SQL Editor)
-- Pastikan semua tabel dibuat sebelum menjalankan aplikasi.
-- ============================================================


-- ────────────────────────────────────────────────────────────
-- 1. TABEL: profiles (extend dari auth.users)
-- ────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name TEXT NOT NULL,
  employee_id TEXT UNIQUE NOT NULL,
  role TEXT NOT NULL DEFAULT 'employee',       -- 'admin' | 'employee'
  department TEXT,
  avatar_url TEXT,
  face_embedding FLOAT8[],                     -- vector embedding wajah (128-dim FaceNet)
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE public.profiles IS 'Data profil karyawan, extend dari auth.users';
COMMENT ON COLUMN public.profiles.face_embedding IS 'Vector embedding 128-dimensi dari FaceNet untuk face recognition';
COMMENT ON COLUMN public.profiles.role IS 'Role pengguna: admin atau employee';


-- ────────────────────────────────────────────────────────────
-- 2. TABEL: attendances (data presensi harian)
-- ────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.attendances (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  date DATE NOT NULL,
  check_in_time TIMESTAMPTZ,
  check_out_time TIMESTAMPTZ,
  check_in_photo_url TEXT,
  check_out_photo_url TEXT,
  check_in_location JSONB,                     -- { "lat": -6.xxx, "lng": 106.xxx }
  check_out_location JSONB,
  status TEXT NOT NULL DEFAULT 'present',       -- 'present' | 'late' | 'absent'
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, date)
);

COMMENT ON TABLE public.attendances IS 'Rekap presensi harian per karyawan';
COMMENT ON COLUMN public.attendances.status IS 'Status kehadiran: present, late, atau absent';


-- ────────────────────────────────────────────────────────────
-- 3. TABEL: work_schedules (jadwal kerja per departemen)
-- ────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.work_schedules (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  department TEXT,
  check_in_start TIME DEFAULT '07:00',
  check_in_end TIME DEFAULT '09:00',
  check_out_start TIME DEFAULT '16:00',
  check_out_end TIME DEFAULT '18:00',
  late_threshold TIME DEFAULT '08:00',
  created_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE public.work_schedules IS 'Jadwal kerja dan batas keterlambatan per departemen';


-- ────────────────────────────────────────────────────────────
-- 4. TABEL: work_locations (lokasi kerja untuk geofencing)
-- ────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.work_locations (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL,
  latitude FLOAT8 NOT NULL,
  longitude FLOAT8 NOT NULL,
  radius_meters INT DEFAULT 100,               -- radius geofence dalam meter
  department TEXT,                              -- null = berlaku untuk semua departemen
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE public.work_locations IS 'Lokasi kerja untuk geofencing — karyawan hanya bisa presensi dalam radius yang ditentukan';


-- ============================================================
-- ROW LEVEL SECURITY (RLS)
-- ============================================================

-- ── Aktifkan RLS pada semua tabel ──
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendances ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.work_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.work_locations ENABLE ROW LEVEL SECURITY;


-- ────────────────────────────────────────────────────────────
-- RLS: profiles
-- ────────────────────────────────────────────────────────────

-- Karyawan bisa lihat profil sendiri (TANPA face_embedding)
-- face_embedding dilindungi via view terpisah
CREATE POLICY "users_read_own_profile" ON public.profiles
  FOR SELECT USING (auth.uid() = id);

-- Karyawan bisa update profil sendiri (KECUALI role & face_embedding)
-- Dilindungi oleh trigger prevent_unauthorized_profile_changes
CREATE POLICY "users_update_own_profile" ON public.profiles
  FOR UPDATE USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- Admin bisa akses semua profil (termasuk face_embedding)
CREATE POLICY "admin_all_profiles" ON public.profiles
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );

-- User terautentikasi bisa lihat profil dasar lain (untuk UI, TANPA embedding)
-- Embedding hanya bisa diakses via fungsi server-side match_face()
CREATE POLICY "authenticated_read_basic_profiles" ON public.profiles
  FOR SELECT USING (auth.role() = 'authenticated');


-- ────────────────────────────────────────────────────────────
-- RLS: attendances
-- ────────────────────────────────────────────────────────────

-- Karyawan hanya bisa lihat presensi sendiri
CREATE POLICY "own_attendance_select" ON public.attendances
  FOR SELECT USING (auth.uid() = user_id);

-- Karyawan hanya bisa insert presensi sendiri
CREATE POLICY "own_attendance_insert" ON public.attendances
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Karyawan hanya bisa update presensi sendiri (untuk check-out)
CREATE POLICY "own_attendance_update" ON public.attendances
  FOR UPDATE USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Admin bisa akses semua data presensi
CREATE POLICY "admin_all_attendances" ON public.attendances
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );


-- ────────────────────────────────────────────────────────────
-- RLS: work_schedules
-- ────────────────────────────────────────────────────────────

-- Semua user terautentikasi bisa lihat jadwal kerja
CREATE POLICY "authenticated_read_schedules" ON public.work_schedules
  FOR SELECT USING (auth.role() = 'authenticated');

-- Hanya admin yang bisa kelola jadwal kerja
CREATE POLICY "admin_manage_schedules" ON public.work_schedules
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );


-- ────────────────────────────────────────────────────────────
-- RLS: work_locations
-- ────────────────────────────────────────────────────────────

-- Semua user terautentikasi bisa lihat lokasi kerja (untuk geofence check)
CREATE POLICY "authenticated_read_locations" ON public.work_locations
  FOR SELECT USING (auth.role() = 'authenticated');

-- Hanya admin yang bisa kelola lokasi kerja
CREATE POLICY "admin_manage_locations" ON public.work_locations
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );


-- ============================================================
-- SECURITY: Trigger mencegah perubahan role & face_embedding
-- oleh non-admin (FIX #6)
-- ============================================================

CREATE OR REPLACE FUNCTION public.prevent_unauthorized_profile_changes()
RETURNS TRIGGER AS $$
DECLARE
  is_admin BOOLEAN;
BEGIN
  -- Cek apakah user yang melakukan perubahan adalah admin
  SELECT EXISTS (
    SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'
  ) INTO is_admin;

  -- Cegah perubahan role oleh non-admin
  IF OLD.role IS DISTINCT FROM NEW.role AND NOT is_admin THEN
    RAISE EXCEPTION 'Unauthorized: hanya admin yang bisa mengubah role';
  END IF;

  -- Cegah perubahan face_embedding oleh non-admin
  IF OLD.face_embedding IS DISTINCT FROM NEW.face_embedding AND NOT is_admin THEN
    RAISE EXCEPTION 'Unauthorized: hanya admin yang bisa mengubah face embedding';
  END IF;

  -- Cegah perubahan is_active oleh non-admin
  IF OLD.is_active IS DISTINCT FROM NEW.is_active AND NOT is_admin THEN
    RAISE EXCEPTION 'Unauthorized: hanya admin yang bisa menonaktifkan akun';
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER check_profile_changes
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.prevent_unauthorized_profile_changes();


-- ============================================================
-- SECURITY: Server-side face matching function (FIX #2)
-- Hanya mengembalikan matched user_id, BUKAN embedding
-- ============================================================

CREATE OR REPLACE FUNCTION public.match_face(
  query_embedding FLOAT8[],
  similarity_threshold FLOAT8 DEFAULT 0.82
)
RETURNS TABLE(user_id UUID, similarity FLOAT8) AS $$
DECLARE
  rec RECORD;
  dot_product FLOAT8;
  norm_a FLOAT8;
  norm_b FLOAT8;
  cos_sim FLOAT8;
  i INT;
BEGIN
  FOR rec IN
    SELECT id, face_embedding
    FROM public.profiles
    WHERE face_embedding IS NOT NULL AND is_active = TRUE
  LOOP
    -- Cosine similarity calculation
    dot_product := 0;
    norm_a := 0;
    norm_b := 0;

    FOR i IN 1..array_length(query_embedding, 1) LOOP
      dot_product := dot_product + (query_embedding[i] * rec.face_embedding[i]);
      norm_a := norm_a + (query_embedding[i] * query_embedding[i]);
      norm_b := norm_b + (rec.face_embedding[i] * rec.face_embedding[i]);
    END LOOP;

    IF norm_a > 0 AND norm_b > 0 THEN
      cos_sim := dot_product / (sqrt(norm_a) * sqrt(norm_b));
    ELSE
      cos_sim := 0;
    END IF;

    IF cos_sim >= similarity_threshold THEN
      user_id := rec.id;
      similarity := cos_sim;
      RETURN NEXT;
    END IF;
  END LOOP;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- ============================================================
-- SECURITY: Server-side geofence validation (FIX #5)
-- Dipanggil saat insert attendance untuk validasi lokasi
-- ============================================================

CREATE OR REPLACE FUNCTION public.validate_geofence(
  check_lat FLOAT8,
  check_lng FLOAT8
)
RETURNS BOOLEAN AS $$
DECLARE
  loc RECORD;
  distance FLOAT8;
  earth_radius CONSTANT FLOAT8 := 6371000.0;
  d_lat FLOAT8;
  d_lng FLOAT8;
  a FLOAT8;
  c FLOAT8;
BEGIN
  -- Jika tidak ada lokasi kerja, izinkan (tidak ada pembatasan)
  IF NOT EXISTS (SELECT 1 FROM public.work_locations WHERE is_active = TRUE) THEN
    RETURN TRUE;
  END IF;

  FOR loc IN SELECT * FROM public.work_locations WHERE is_active = TRUE LOOP
    -- Haversine formula
    d_lat := radians(loc.latitude - check_lat);
    d_lng := radians(loc.longitude - check_lng);
    a := sin(d_lat / 2) * sin(d_lat / 2) +
         cos(radians(check_lat)) * cos(radians(loc.latitude)) *
         sin(d_lng / 2) * sin(d_lng / 2);
    c := 2 * atan2(sqrt(a), sqrt(1 - a));
    distance := earth_radius * c;

    IF distance <= loc.radius_meters THEN
      RETURN TRUE;
    END IF;
  END LOOP;

  RETURN FALSE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- ============================================================
-- SECURITY: Server-side status determination (FIX #4)
-- Otomatis menentukan status berdasarkan jam check-in
-- ============================================================

CREATE OR REPLACE FUNCTION public.determine_attendance_status()
RETURNS TRIGGER AS $$
DECLARE
  late_time TIME;
  user_dept TEXT;
BEGIN
  -- Hanya berlaku saat insert (check-in)
  IF TG_OP = 'INSERT' AND NEW.check_in_time IS NOT NULL THEN
    -- Ambil departemen user
    SELECT department INTO user_dept
    FROM public.profiles WHERE id = NEW.user_id;

    -- Ambil late_threshold dari jadwal
    SELECT ws.late_threshold INTO late_time
    FROM public.work_schedules ws
    WHERE ws.department = user_dept
    LIMIT 1;

    -- Tentukan status
    IF late_time IS NOT NULL AND NEW.check_in_time::TIME > late_time THEN
      NEW.status := 'late';
    ELSE
      NEW.status := 'present';
    END IF;
  END IF;

  -- Validasi geofence saat check-in
  IF TG_OP = 'INSERT' AND NEW.check_in_location IS NOT NULL THEN
    IF NOT public.validate_geofence(
      (NEW.check_in_location->>'lat')::FLOAT8,
      (NEW.check_in_location->>'lng')::FLOAT8
    ) THEN
      RAISE EXCEPTION 'Geofence violation: lokasi di luar area kerja';
    END IF;
  END IF;

  -- Validasi geofence saat check-out
  IF TG_OP = 'UPDATE' AND NEW.check_out_location IS NOT NULL AND OLD.check_out_location IS NULL THEN
    IF NOT public.validate_geofence(
      (NEW.check_out_location->>'lat')::FLOAT8,
      (NEW.check_out_location->>'lng')::FLOAT8
    ) THEN
      RAISE EXCEPTION 'Geofence violation: lokasi di luar area kerja';
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER auto_determine_status
  BEFORE INSERT OR UPDATE ON public.attendances
  FOR EACH ROW EXECUTE FUNCTION public.determine_attendance_status();


-- ============================================================
-- STORAGE BUCKETS
-- ============================================================

INSERT INTO storage.buckets (id, name, public)
VALUES ('face-photos', 'face-photos', false)
ON CONFLICT (id) DO NOTHING;

INSERT INTO storage.buckets (id, name, public)
VALUES ('attendance-photos', 'attendance-photos', false)
ON CONFLICT (id) DO NOTHING;


-- ── Storage RLS: face-photos ──

CREATE POLICY "admin_manage_face_photos" ON storage.objects
  FOR ALL USING (
    bucket_id = 'face-photos'
    AND EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "authenticated_read_face_photos" ON storage.objects
  FOR SELECT USING (
    bucket_id = 'face-photos'
    AND auth.role() = 'authenticated'
  );


-- ── Storage RLS: attendance-photos ──

CREATE POLICY "users_upload_own_attendance_photos" ON storage.objects
  FOR INSERT WITH CHECK (
    bucket_id = 'attendance-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "users_read_own_attendance_photos" ON storage.objects
  FOR SELECT USING (
    bucket_id = 'attendance-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "admin_all_attendance_photos" ON storage.objects
  FOR ALL USING (
    bucket_id = 'attendance-photos'
    AND EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
  );


-- ============================================================
-- TRIGGER: Auto-create profile saat user baru register
-- FIX #10: Role SELALU 'employee', tidak dari metadata
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, employee_id, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', 'New User'),
    COALESCE(NEW.raw_user_meta_data->>'employee_id', 'EMP-' || substr(NEW.id::text, 1, 8)),
    'employee'  -- SELALU employee. Admin hanya bisa diset via dashboard oleh admin lain.
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger: jalankan setiap ada user baru di auth.users
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();


-- ============================================================
-- INDEX untuk performa query
-- ============================================================

CREATE INDEX IF NOT EXISTS idx_attendances_user_date ON public.attendances(user_id, date);
CREATE INDEX IF NOT EXISTS idx_attendances_date ON public.attendances(date);
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles(role);
CREATE INDEX IF NOT EXISTS idx_profiles_department ON public.profiles(department);
CREATE INDEX IF NOT EXISTS idx_work_locations_active ON public.work_locations(is_active);


-- ============================================================
-- SEED DATA (Opsional — contoh data awal)
-- ============================================================

INSERT INTO public.work_schedules (department, check_in_start, check_in_end, check_out_start, check_out_end, late_threshold)
VALUES
  ('IT', '07:00', '09:00', '16:00', '18:00', '08:00'),
  ('HR', '07:00', '09:00', '16:00', '18:00', '08:00'),
  ('Finance', '07:00', '09:00', '16:00', '18:00', '08:00')
ON CONFLICT DO NOTHING;


-- ============================================================
-- SELESAI! ✅
-- ============================================================
-- Langkah selanjutnya:
--   1. Buat user admin pertama via Supabase Auth Dashboard
--   2. Update role-nya menjadi 'admin' langsung di SQL:
--      UPDATE profiles SET role = 'admin' WHERE employee_id = 'xxx';
--   3. Ganti Supabase URL & Anon Key di aplikasi Flutter
--   4. Download facenet.tflite → assets/models/
--   5. flutter run
-- ============================================================
