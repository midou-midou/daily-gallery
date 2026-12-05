# 注册数据模型

与现有users.id/Auth subject关联，不改旧照片外键；时间UTC，主键UUID。

## 瞬态表单

email、username、password、password_confirmation、touched/errors、两个visibility开关、submitting和结果状态。除email/username可在当前页保留外，密码仅存当前表单生命周期；离开注册页（含去确认页）清空。receipt可用平台安全存储保存24h用于确认恢复，不能保存密码、确认密码或OTP。

## RegistrationIntent（应用私有表）

- id UUID，email_key ASCII小写邮箱，唯一；candidate_user_id UUID，在调用Auth前持久生成，unique。
- requested_username（按规则trim后2–30 grapheme），registration_nonce（服务端随机操作标识）、state、profile_ready_at?、auth_created_at?、last_error_code?、lease_until?、created_at/updated_at。
- state: prepared → identity_created → profile_ready → confirmation_requested → completed；依赖临时失败记录retryable_error并保留恢复阶段；遇到既有邮箱不同identity → existing_noop，不写旧身份或资料。
- 不保存password/confirmation/OTP/请求body；首次成功身份创建后，不改变requested_username或凭据。首次外部调用前失败可在本人重新提交时以当前瞬态密码继续；外部结果未知必须先查candidate_user_id，不能用新密码执行update。
- GORM以email_key唯一插入取得协调行，短事务认领有界lease，外部HTTP在事务外；租约恢复通过candidate_user_id查询Auth，核对服务器app_metadata.registration_id及邮箱。另一个邮箱占用目标ID或元数据不匹配时fail-closed，不合并。
- identity_created后的username仅由intent首次值创建users行，不能用重复请求body改资料。所有状态变动有条件更新，租约失效旧worker不得覆盖新结果。

## RegistrationReceipt

- id、token_hash（至少256位随机token的hash）、intent_id?、email_key、created_at、expires_at（24h）、last_resend_at?；新邮箱/既有邮箱均生成同形receipt。
- 客户端不得得知intent_id/user_id/exists。GET统一受理状态，既有邮箱返回相同结果；token为能力秘密，no-store，日志禁写。
- 幂等键UUID作用于初始提交，receipt重放使用服务端HMAC派生同一随机外观token，密钥运行时注入；表中仅存hash及派生版本，不明文保存token。相同key绑定规范化email和username，改变二者返回409（仅键冲突，不反映账户存在性）；不持久化密码摘要作请求指纹。
- 成功后清理临时错误、24h后销毁receipt；intent已完成保留最少关联字段用于旧幂等保护及邮箱协调，不保留敏感body。

## UserProfile（既有users）

id严格等于Auth ID；display_name映射注册username，重复用户名允许，不建唯一索引。仅本次确认由intent创建的新身份可插入注册资料；已有users行永不由注册覆盖。旧用户名原值不重写；2–30 grapheme规则仅施加新注册。现有users.display_name的80码点CHECK与新规则不兼容，必须通过版本化迁移删除该上限，保留text、NOT NULL和非空约束（char_length(btrim(display_name)) >= 1）；不得裁切用户名、改动UUID或重建用户。迁移前识别真实CHECK名称，按实际定义审阅后替换，不删除无关约束。完整2–30字形/字符规则由Go权威校验保证，数据库不伪造char_length等价字形计数。

该变更列入supabase/migrations/202611100001_registration.sql，在首次注册资料插入前生效；测试包含30个家庭Emoji（总码点>80）完整写入与旧用户名/照片外键保留。回滚不得自动恢复80上限；如新数据已超出旧约束，必须先做兼容性评估，不截断用户数据。新users行缺失时使用GORM OnConflict DoNothing恢复并复查ID/原intent资料，禁止每个鉴权请求upsert覆盖。

## AuthIdentity（外部管理）

Supabase保存邮箱、密码hash、email_confirmed_at与稳定ID，应用不直接写auth.users。新身份Admin create以email_confirm=false，app_metadata.registration_id仅服务器设置。公共user_metadata不是验证/权限依据。

## 门禁与恢复

- 注册成功受理不建立已登录session。SDK验证email OTP后，Go读取可信Auth用户确认email_confirmed_at非空，并检查本地profile ready。验证状态不能取自用户可写metadata。
- profile失败可通过后端已记录intent自动恢复；JWT已验证但profile未ready返回503 PROFILE_PENDING，客户端保留session但不展示空间，重试bootstrap。
- 重复未确认账号也不能改密码/用户名；注册路径只resend signup，不调用MagicLink。现有OTP登录对已验证身份保持；未确认身份导向signup confirmation。
- 网络断开、服务崩溃或重启后，凭candidate UUID+nonce恢复外部成功结果。未成功且缺瞬态密码时等待重新填写，不从磁盘还原密码。确认页无条件提供返回填写入口，同key重提必须检查并恢复prepared/retryable_error阶段，不能因receipt已存在直接短路返回202。候选身份不存在且租约可领取时才以本次内存密码创建；候选已存在则核验邮箱/nonce后恢复资料/确认，不改变其密码。provider结果仍未知时保持通用受理，不盲目创建另一个UUID。新旧邮箱得到相同操作入口与提示。
- 全局Auth/DB故障返回依赖不可用；单账户重复分支不可作为对外错误差异。无法确保不泄漏的局部状态只显示通用202，并允许receipt重发或返回登录。
