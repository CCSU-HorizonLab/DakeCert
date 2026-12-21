-- V61: 实验环境镜像注册表改名——统一 ccsuhorizonlab/ 命名空间前缀（v6.1.0）
-- 背景：lab-env-*（学生环境档）与 grader-*（判分层）此前是裸名（lab-env-term:1.0 等），与
--   dake-* 发布镜像的 Hub 全名 ccsuhorizonlab/<仓库>:<tag> 不一致，v6.1.0 起统一加前缀
--   （实验镜像均不发布 Docker Hub，实验主机本地构建）。镜像引用是数据不是代码：
--   lab_image 注册表（教师端「实验环境镜像」下拉）与 question_desktop.image（每题选档）
--   都按全名匹配 agent 侧 docker 镜像，所以改名必须同步改存量行。
-- 范围：四个内置学生档（term/code/desktop/os011）。grader-* 不进 DB（host 级
--   LAB_GRADER_IMAGE / lab.grader-image 默认值已随代码改）；教师自建并自行登记的其它镜像不动。
-- 配套：V54 种子已改为前缀名（NOT EXISTS 兼认裸名旧键），本脚本幂等、可重跑。
-- 升级顺序：实验主机先就位新名镜像（本地重建，或 docker tag 旧名→新名）并换新 agent，
--   再/同时执行本脚本——注册表与 agent 镜像名不一致期间开实验题会报「镜像不存在」。
-- 幂等：WHERE 条件即幂等；可重跑。

UPDATE lab_image
SET image = 'ccsuhorizonlab/' || image, update_time = now()
WHERE image IN ('lab-env-term:1.0', 'lab-env-code:1.0', 'lab-env-desktop:1.0', 'lab-env-os011:1.0');

UPDATE question_desktop
SET image = 'ccsuhorizonlab/' || image, update_time = now()
WHERE image IN ('lab-env-term:1.0', 'lab-env-code:1.0', 'lab-env-desktop:1.0', 'lab-env-os011:1.0');

INSERT INTO sys_schema_version (version, description, script, applied_by)
VALUES ('V61', '实验环境镜像注册表改名：lab_image / question_desktop 存量行加 ccsuhorizonlab/ 前缀', 'V61__lab_image_registry_prefix.sql', 'migration')
ON CONFLICT (version) DO NOTHING;
