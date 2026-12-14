-- V56: 品牌三键 sys_config 幂等对齐（42 轮 #11）
-- 背景：品牌口径换新（达课 · 工程教育认证数智平台）只落了种子 dake_local.sql——
--   2023 年起的存量库三行还在旧值，前端标题取的是 sys_config 运行值，存量部署永远
--   显示旧品牌。UPDATE-only：三行自 2023 年即在库里（NOT EXISTS 旧库存量场景不存在）。
-- 注意：管理员若自行改过标题，本迁移会盖回品牌默认值——这是刻意的（品牌口径统一），
--   之后仍可在系统参数页自行再改。
UPDATE sys_config SET config_value = '达课 · 工程教育认证数智平台', operator = 'migration', update_time = now()
WHERE config_key = 'sys_admin_main_title' AND is_deleted = false AND config_value <> '达课 · 工程教育认证数智平台';

UPDATE sys_config SET config_value = '达课 · 工程教育认证数智平台', operator = 'migration', update_time = now()
WHERE config_key = 'sys_web_sub_title_one' AND is_deleted = false AND config_value <> '达课 · 工程教育认证数智平台';

UPDATE sys_config SET config_value = 'Dake - Engineering Education Accreditation Platform', operator = 'migration', update_time = now()
WHERE config_key = 'sys_admin_sub_title' AND is_deleted = false AND config_value <> 'Dake - Engineering Education Accreditation Platform';

INSERT INTO sys_schema_version (version, description, script, applied_by)
VALUES ('V56', '品牌三键 sys_config 幂等对齐（存量库换新品牌口径）', 'V56__brand_sysconfig.sql', 'migration')
ON CONFLICT (version) DO NOTHING;
