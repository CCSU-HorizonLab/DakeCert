-- V55: sys_user.phone 部分索引（2026-12-04）
-- 消费方：IdentifyService.findUserByPhone（手机号登录链 + 绑号占用检查）——
--   WHERE phone = ? AND is_deleted = false ORDER BY id LIMIT 1，此前全表扫。
-- 部分索引与查询条件精确匹配（只索引活账号）；不能 UNIQUE：同号多账号是既有事实
-- （生产实测 15011111111 曾被 12 个账号占用），LIMIT 1 语义保持不变。
CREATE INDEX IF NOT EXISTS sys_user_idx_phone ON public.sys_user USING btree (phone) WHERE (is_deleted = false);

INSERT INTO sys_schema_version (version, description, script, applied_by)
VALUES ('V55', 'sys_user.phone 部分索引（手机号登录链 findUserByPhone）', 'V55__sys_user_phone_index.sql', 'migration')
ON CONFLICT (version) DO NOTHING;
