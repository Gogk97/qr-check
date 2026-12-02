-- ============================================================================
-- Hapus akun mandiri (syarat Google Play: "Data deletion" harus tersedia
-- DI DALAM aplikasi, bukan hanya lewat tautan web).
-- ----------------------------------------------------------------------------
-- Menghapus seluruh data pengguna yang sedang login:
--   ad_reward_events, quota_ledger, rpc_rate_limits, play_purchases, profiles,
--   lalu baris auth.users.
--
-- Foto QRIS TIDAK ikut dihapus — foto berada di galeri pengguna dan tidak
-- pernah diunggah ke server.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.delete_my_account()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RETURN json_build_object('success', false, 'code', 'UNAUTHORIZED');
  END IF;

  DELETE FROM public.ad_reward_events WHERE user_id = v_uid;
  DELETE FROM public.quota_ledger     WHERE user_id = v_uid;
  DELETE FROM public.rpc_rate_limits  WHERE user_id = v_uid;
  DELETE FROM public.play_purchases   WHERE user_id = v_uid;
  DELETE FROM public.profiles         WHERE id = v_uid;

  -- Hapus identitas login. Bila role tidak berwenang, laporkan agar app tidak
  -- mengira akun sudah hilang padahal masih ada.
  BEGIN
    DELETE FROM auth.users WHERE id = v_uid;
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN json_build_object('success', false, 'code', 'AUTH_DELETE_FORBIDDEN');
  END;

  RETURN json_build_object('success', true);
END;
$$;

REVOKE ALL ON FUNCTION public.delete_my_account() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_my_account() TO authenticated;
