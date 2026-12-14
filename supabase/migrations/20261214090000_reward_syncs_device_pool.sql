-- ============================================================================
-- FIX — kuota dari rewarded ad hilang setelah logout/login akun tamu.
-- ----------------------------------------------------------------------------
-- Gejala: kuota habis (0) → tonton iklan (+1) → logout → login tamu lagi
--         → kuota kembali 0.
--
-- Akar masalah:
--   * `claim_ad_reward` (client) dan `claim_ad_reward_for` (SSV) menambah
--     `profiles.remaining_quota` TANPA menyinkronkan `device_allowances`
--     (pool kuota perangkat).
--   * `claim_device_welcome_quota` — dipanggil setiap login — mengisi profil
--     dari pool perangkat. Karena pool tidak ikut naik, reward terhapus.
--   * Konsumsi kuota (`consume_quota`) memang sudah sinkron ke pool, jadi
--     hanya jalur reward yang bolong.
--
-- Perbaikan:
--   1. Ketiga fungsi reward (client, SSV, legacy) menyinkronkan pool perangkat.
--   2. Backfill: pool perangkat dinaikkan ke nilai profil tertinggi pada
--      perangkat yang sama, supaya reward yang sudah "hilang" ikut pulih.
-- ============================================================================

-- ------------------------------------------------------------------ 1. client
CREATE OR REPLACE FUNCTION public.claim_ad_reward(p_ref_id text DEFAULT NULL)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid   UUID := auth.uid();
  v_quota INT;
  v_today INT;
  v_ref   TEXT;
BEGIN
  IF v_uid IS NULL THEN
    RETURN json_build_object('success', false, 'code', 'UNAUTHORIZED');
  END IF;
  IF NOT public.check_rate_limit('claim_ad_reward', 20, interval '1 hour') THEN
    RETURN json_build_object('success', false, 'code', 'RATE_LIMITED');
  END IF;

  SELECT count(*) INTO v_today
  FROM public.ad_reward_events
  WHERE user_id = v_uid AND created_at > now() - interval '1 day';

  IF v_today >= 5 THEN
    RETURN json_build_object('success', false, 'code', 'DAILY_LIMIT_REACHED');
  END IF;

  v_ref := COALESCE(NULLIF(trim(p_ref_id), ''), 'auto_' || gen_random_uuid()::text);

  INSERT INTO public.ad_reward_events (transaction_id, user_id)
  VALUES ('client:' || v_ref, v_uid)
  ON CONFLICT (transaction_id) DO NOTHING;

  IF NOT FOUND THEN
    SELECT remaining_quota INTO v_quota FROM public.profiles WHERE id = v_uid;
    RETURN json_build_object('success', true, 'replayed', true, 'remaining_quota', v_quota);
  END IF;

  UPDATE public.profiles
  SET remaining_quota = remaining_quota + 1, updated_at = now()
  WHERE id = v_uid
  RETURNING remaining_quota INTO v_quota;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile % not found', v_uid;
  END IF;

  -- PENTING: kuota tamu mengikuti perangkat, jadi reward harus ikut ke pool.
  UPDATE public.device_allowances d
  SET remaining_quota = v_quota, last_seen_at = now()
  FROM public.profiles p
  WHERE p.id = v_uid AND p.device_id IS NOT NULL AND d.device_id = p.device_id;

  INSERT INTO public.quota_ledger (user_id, delta, reason, balance_after, ref_id)
  VALUES (v_uid, 1, 'AD_REWARD', v_quota, 'client_ad_' || v_ref);

  RETURN json_build_object('success', true, 'remaining_quota', v_quota);
END;
$$;

REVOKE ALL ON FUNCTION public.claim_ad_reward(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_ad_reward(text) TO authenticated;

-- --------------------------------------------------------------------- 2. SSV
CREATE OR REPLACE FUNCTION public.claim_ad_reward_for(
  p_user   uuid,
  p_ref_id text DEFAULT NULL
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_quota INT;
  v_today INT;
  v_ref   TEXT;
BEGIN
  IF p_user IS NULL THEN
    RETURN json_build_object('success', false, 'code', 'UNAUTHORIZED');
  END IF;

  IF NOT public.check_rate_limit_for(p_user, 'claim_ad_reward_ssv', 20, interval '1 hour') THEN
    RETURN json_build_object('success', false, 'code', 'RATE_LIMITED');
  END IF;

  SELECT count(*) INTO v_today
  FROM public.ad_reward_events
  WHERE user_id = p_user AND created_at > now() - interval '1 day';

  IF v_today >= 5 THEN
    RETURN json_build_object('success', false, 'code', 'DAILY_LIMIT_REACHED');
  END IF;

  v_ref := COALESCE(NULLIF(trim(p_ref_id), ''), 'auto_' || gen_random_uuid()::text);

  INSERT INTO public.ad_reward_events (transaction_id, user_id)
  VALUES ('ssv:' || v_ref, p_user)
  ON CONFLICT (transaction_id) DO NOTHING;

  IF NOT FOUND THEN
    SELECT remaining_quota INTO v_quota FROM public.profiles WHERE id = p_user;
    RETURN json_build_object('success', true, 'replayed', true, 'remaining_quota', v_quota);
  END IF;

  UPDATE public.profiles
  SET remaining_quota = remaining_quota + 1, updated_at = now()
  WHERE id = p_user
  RETURNING remaining_quota INTO v_quota;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'code', 'PROFILE_NOT_FOUND');
  END IF;

  UPDATE public.device_allowances d
  SET remaining_quota = v_quota, last_seen_at = now()
  FROM public.profiles p
  WHERE p.id = p_user AND p.device_id IS NOT NULL AND d.device_id = p.device_id;

  INSERT INTO public.quota_ledger (user_id, delta, reason, balance_after, ref_id)
  VALUES (p_user, 1, 'AD_REWARD', v_quota, 'ssv_' || v_ref);

  RETURN json_build_object('success', true, 'remaining_quota', v_quota);
END;
$$;

REVOKE ALL ON FUNCTION public.claim_ad_reward_for(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_ad_reward_for(uuid, text) TO service_role;

-- ------------------------------------------------------------------ 3. legacy
CREATE OR REPLACE FUNCTION public.grant_ad_reward(p_user_id uuid, p_transaction_id text)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_quota int;
BEGIN
  IF p_transaction_id IS NULL OR length(p_transaction_id) = 0 THEN
    RETURN json_build_object('success', false, 'code', 'INVALID_TRANSACTION');
  END IF;

  INSERT INTO public.ad_reward_events (transaction_id, user_id)
  VALUES (p_transaction_id, p_user_id)
  ON CONFLICT (transaction_id) DO NOTHING;
  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'code', 'DUPLICATE_TRANSACTION');
  END IF;

  UPDATE public.profiles
  SET remaining_quota = remaining_quota + 1, updated_at = now()
  WHERE id = p_user_id
  RETURNING remaining_quota INTO v_quota;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile % not found', p_user_id;
  END IF;

  UPDATE public.device_allowances d
  SET remaining_quota = v_quota, last_seen_at = now()
  FROM public.profiles p
  WHERE p.id = p_user_id AND p.device_id IS NOT NULL AND d.device_id = p.device_id;

  INSERT INTO public.quota_ledger (user_id, delta, reason, balance_after, ref_id)
  VALUES (p_user_id, 1, 'AD_REWARD', v_quota, p_transaction_id);

  RETURN json_build_object('success', true, 'remaining_quota', v_quota);
END;
$$;

REVOKE EXECUTE ON FUNCTION public.grant_ad_reward(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.grant_ad_reward(uuid, text) TO service_role;

-- ------------------------------------------------------- 4. backfill pool
-- Pulihkan reward yang sudah terlanjur hilang: pool perangkat dinaikkan ke
-- nilai profil tertinggi pada perangkat yang sama (tanpa menurunkan apa pun).
WITH per_device AS (
  SELECT p.device_id, MAX(p.remaining_quota) AS q
  FROM public.profiles p
  WHERE p.device_id IS NOT NULL
    AND p.is_pro = false
  GROUP BY p.device_id
)
UPDATE public.device_allowances d
SET remaining_quota = GREATEST(d.remaining_quota, pd.q),
    last_seen_at    = now()
FROM per_device pd
WHERE d.device_id = pd.device_id
  AND d.remaining_quota < pd.q;
