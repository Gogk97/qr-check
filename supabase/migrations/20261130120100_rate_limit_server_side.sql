-- ============================================================================
-- R2 — Rate limit versi server-side untuk Edge Function
-- ----------------------------------------------------------------------------
-- check_rate_limit() yang lama memakai auth.uid(), sehingga hanya bisa dipakai
-- dari RPC yang dipanggil klien. Edge Function memakai service_role sehingga
-- auth.uid() bernilai NULL → fungsi lama selalu mengembalikan false.
--
-- check_rate_limit_for() menerima user id secara eksplisit dan hanya boleh
-- dieksekusi oleh service_role. check_rate_limit() kini mendelegasikan ke sana
-- agar logika bucket tetap satu sumber.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.check_rate_limit_for(
  p_user   UUID,
  p_action TEXT,
  p_max    INT,
  p_window INTERVAL
) RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_bucket TIMESTAMPTZ;
  v_hits   INT;
BEGIN
  IF p_user IS NULL THEN
    RETURN false;
  END IF;

  IF p_window IS NULL OR extract(epoch FROM p_window) <= 0 THEN
    p_window := interval '1 hour';
  END IF;

  v_bucket := to_timestamp(
    floor(extract(epoch FROM now()) / extract(epoch FROM p_window)) * extract(epoch FROM p_window)
  );

  INSERT INTO public.rpc_rate_limits (user_id, action, window_start, hits)
  VALUES (p_user, p_action, v_bucket, 1)
  ON CONFLICT (user_id, action, window_start)
  DO UPDATE SET hits = public.rpc_rate_limits.hits + 1
  RETURNING hits INTO v_hits;

  RETURN v_hits <= p_max;
END;
$$;

-- Hanya service_role yang boleh memanggil dengan user id sembarang.
REVOKE ALL ON FUNCTION public.check_rate_limit_for(uuid, text, int, interval)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_rate_limit_for(uuid, text, int, interval)
  TO service_role;

-- Versi lama tetap dipakai RPC klien; sekarang mendelegasikan.
CREATE OR REPLACE FUNCTION public.check_rate_limit(
  p_action TEXT,
  p_max    INT,
  p_window INTERVAL
) RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN public.check_rate_limit_for(auth.uid(), p_action, p_max, p_window);
END;
$$;

REVOKE ALL ON FUNCTION public.check_rate_limit(text, int, interval)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_rate_limit(text, int, interval)
  TO service_role;
