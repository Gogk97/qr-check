-- ============================================================================
-- R1 — RLS untuk tabel profiles (reproducible di semua environment)
-- ----------------------------------------------------------------------------
-- Sebelumnya kebijakan ini hanya dibuat lewat dashboard sehingga tidak ikut
-- terbawa saat project dipulihkan/dipindah. Migrasi ini idempotent:
-- aman dijalankan berulang dan tidak menghapus data.
--
-- Aturan:
--   * anon              : tidak punya akses apa pun
--   * authenticated     : hanya boleh MELIHAT dan MENGUBAH barisnya sendiri
--   * kolom sensitif    : is_pro, pro_source, device_id, remaining_quota
--                         TIDAK termasuk kolom yang boleh di-UPDATE klien
--                         (lihat 20261117150000_security_hardening.sql)
-- ============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Tidak ada akses langsung untuk anon.
REVOKE ALL ON public.profiles FROM anon;

-- Authenticated hanya boleh membaca; hak UPDATE sudah dibatasi per kolom
-- oleh migrasi security_hardening.
GRANT SELECT ON public.profiles TO authenticated;

-- Baca baris sendiri saja.
DROP POLICY IF EXISTS "profiles_select_own" ON public.profiles;
CREATE POLICY "profiles_select_own"
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (auth.uid() = id);

-- Ubah baris sendiri saja (kolom tetap dibatasi oleh GRANT kolom).
DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own"
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- Tidak ada policy INSERT/DELETE untuk klien:
-- pembuatan profil dilakukan trigger auth.users, penghapusan lewat service_role.
