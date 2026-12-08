-- ============================================================================
-- FIX — hapus akun gagal untuk SEMUA pengguna yang pernah memakai kuota.
-- ----------------------------------------------------------------------------
-- Gejala: menekan "Hapus Akun Permanen" memunculkan
--   PostgrestException(message: quota_ledger is append-only, code: P0001, 400)
-- dan akun tidak terhapus.
--
-- Akar masalah: migrasi 20261202120000 menghapus baris quota_ledger, tetapi
-- trigger trg_ledger_immutable (schema.sql) melempar exception untuk
-- UPDATE **maupun** DELETE. Setiap akun nyata punya minimal satu baris ledger
-- (INITIAL dari claim_device_welcome_quota), jadi RPC selalu gagal — guest
-- paling cepat kena karena kuota awal guest diklaim di login pertama.
--
-- Perbaikan:
--   1. Trigger tetap append-only untuk UPDATE. DELETE hanya diizinkan bila
--      transaksi menyalakan flag `qristal.ledger_purge` (transaction-local).
--   2. delete_my_account() menyalakan flag tersebut, jadi satu-satunya jalan
--      menghapus ledger adalah lewat RPC penghapusan akun ini.
--   3. reviewed_by pada payments dilepas lebih dulu supaya FK ke auth.users
--      tidak menghalangi penghapusan identitas login.
--   4. Error tak terduga dikembalikan sebagai JSON {success:false, code, detail}
--      agar aplikasi bisa menampilkan pesan yang jelas, bukan error mentah.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.block_ledger_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  -- Append-only terhadap UPDATE selalu berlaku.
  -- DELETE hanya boleh lewat jalur penghapusan akun (delete_my_account).
  IF TG_OP = 'DELETE'
     AND COALESCE(current_setting('qristal.ledger_purge', true), 'off') = 'on' THEN
    RETURN OLD;
  END IF;

  RAISE EXCEPTION 'quota_ledger is append-only';
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_my_account()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid        uuid := auth.uid();
  v_ledger     int  := 0;
  v_reviewed   int  := 0;
BEGIN
  IF v_uid IS NULL THEN
    RETURN json_build_object('success', false, 'code', 'UNAUTHORIZED');
  END IF;

  -- Izin hapus baris ledger hanya untuk transaksi ini.
  PERFORM set_config('qristal.ledger_purge', 'on', true);

  DELETE FROM public.quota_ledger WHERE user_id = v_uid;
  GET DIAGNOSTICS v_ledger = ROW_COUNT;

  DELETE FROM public.ad_reward_events WHERE user_id = v_uid;
  DELETE FROM public.rpc_rate_limits  WHERE user_id = v_uid;
  DELETE FROM public.play_purchases   WHERE user_id = v_uid;

  -- payments milik user ikut terhapus lewat cascade profiles; jejak audit
  -- reviewed_by (bila user pernah menjadi admin) harus dilepas agar
  -- auth.users bisa dihapus.
  UPDATE public.payments SET reviewed_by = NULL WHERE reviewed_by = v_uid;
  GET DIAGNOSTICS v_reviewed = ROW_COUNT;

  DELETE FROM public.profiles WHERE id = v_uid;

  -- Hapus identitas login. Bila role tidak berwenang, laporkan agar app tidak
  -- mengira akun sudah hilang padahal masih ada.
  BEGIN
    DELETE FROM auth.users WHERE id = v_uid;
  EXCEPTION
    WHEN insufficient_privilege THEN
      RETURN json_build_object('success', false, 'code', 'AUTH_DELETE_FORBIDDEN');
    WHEN foreign_key_violation THEN
      RETURN json_build_object('success', false, 'code', 'FK_CONSTRAINT',
                               'detail', SQLERRM);
  END;

  RETURN json_build_object(
    'success', true,
    'deleted_ledger_rows', v_ledger,
    'released_audit_rows', v_reviewed
  );
EXCEPTION
  WHEN OTHERS THEN
    RETURN json_build_object('success', false, 'code', SQLSTATE,
                             'detail', SQLERRM);
END;
$$;

REVOKE ALL ON FUNCTION public.delete_my_account() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_my_account() TO authenticated;
