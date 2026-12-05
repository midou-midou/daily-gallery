# 注册接口与认证契约

所有接口TLS，JSON UTF-8，请求体≤8KiB，响应Cache-Control:no-store。匿名注册接口不得经过现有强制Bearer中间件；旧照片接口继续强制已验证成员身份。错误包含error.code、field_errors（不含输入值）、request_id、server_now。

## POST /v1/auth/registrations（匿名）

Header Idempotency-Key: UUID；body: email、username、password、password_confirmation（四项字符串）。拒绝重复JSON键、未知字段、非法UTF-8及未配对代理，错误400 INVALID_REQUEST。四项按validation.md校验，失败422 VALIDATION_FAILED，各字段对应必填/格式/长度/控制字符/不一致错误；本地无效不发此请求，服务端仍完整检查。

合法输入统一202，data={status:accepted,receipt:<opaque>,expires_at:<UTC>,message:若该邮箱可用于注册，请查看验证邮件；已有账户可返回登录}，附request_id/server_now。不返回账户存在性、user ID、Auth错误或session。初次和重复邮箱以及未验证已有邮箱均相同响应结构，既有用户原密码和username不修改。

密码只在本次内存调用用于Admin create新的candidate UUID，不转发confirmation，不调用普通signup、updateUser或upsert旧密码。服务端先持久协调行，短租约序列化，超时先查candidate UUID+server nonce；不在日志、队列、DB、idempotence记录保存原密码或确认密码。

同key且相同规范化email/username重放返回同receipt，但必须先推进或恢复同一intent，不能因已有receipt跳过未完成的创建。候选不存在且旧租约已结束时可用本次内存password继续首次创建；候选存在先核验UUID/邮箱/nonce，永不以重新提交的password覆盖已经完成的创建。客户端重试保持同key与同输入，超时结果unknown；键不匹配409 IDEMPOTENCY_KEY_REUSED，与email是否存在无关。请求预算5s，尚在进行返回202并由receipt通用状态恢复；缺少密码的未创建流程需用户重新提交，不无界后台持有密码。

所有202及status响应统一包含actions=[resend,reenter_form]，确认页始终允许返回填写并说明“若未收到邮件，可重新填写后继续提交；这不会修改已有账户密码”。动作不依赖邮箱是否存在。返回后只恢复email/username、receipt及原幂等键，两个密码框为空；email/username不变则用原键完整重提，修改二者则新键。重新填写密码只用于尚未成功的首次创建，不能作为改密通道；若第一次已成功，后来输入不同密码不得覆盖它。响应不得声称重新填写一定会改变密码或一定已发送邮件。

## GET /v1/auth/registrations/status（匿名能力令牌）

Header X-Registration-Receipt，禁止URL携带token。有效receipt统一200 {status:accepted,expires_at,message:<通用提示>}，不区分新旧邮箱及内部恢复阶段；无效/过期统一410 RECEIPT_UNAVAILABLE。前台不通过此接口推断注册已验证成功。此接口用于确认回执仍有效及提供统一actions=[resend,reenter_form]，不暴露资料准备内部状态；轮询本身不能恢复缺少密码的创建，前端不得无限等待邮件而隐藏重填入口。

## POST /v1/auth/registrations/resend（匿名能力令牌）

同receipt header，成功统一202通用提示；新身份与已有未验证邮箱均调用Auth resend(type=signup)，已有已验证邮箱不改变凭据并保持同响应。60s冷却，429 RETRY_LATER含retry_after；限制每receipt/邮箱每小时5次、每IP每小时20次，以DB持久计数及事务实现，禁止进程重启绕过。发送全局故障503暂不可用，provider账户相关差异映射为通用受理，避免枚举。收件箱中邮件包含Token，不放注册密码。

初始注册邮件也走此受限通道；邮件尝试可持久重试但只含receipt/intent ID，无密码；重发任务终止于24h或成功，重复邮件有冷却约束。

## 既有邮箱验证与OTP登录

注册页使用resend signup而非AuthController.sendOtp；验证仍通过supabase_flutter.verifyOTP(type:email,email,token)，不自动确认email。OTP有效期3600s、长度6位、重发至少60s，supabase配置与邮件模板相同；这些需在实际Auth版本验证。错误OTP提示无效或过期，不显示provider原异常。

受控发码核心服务置于apps/api/internal/auth/code_service.go，在基础阶段实现并供网关及后续login-code路由共用；只能依赖provider、身份查询及独立的发码限流接口，不能导入registration handler或依赖注册表。code limiter有持久DB实现，在基础阶段建独立表，注册特有额度另由registration limiter处理，两者职责不重叠。

Go新增POST /v1/auth/login-code，匿名body=email，通用202及限流；已验证用户才发送既有OTP登录邮件，已知未验证用户走signup resend；未知邮箱不自动建新账号且同形提示。LoginScreen保留邮箱验证码登录，仅将发码调用转到受控入口。旧客户端POST /auth/v1/otp也由Go接管并运行相同逻辑。Auth必须自托管于私网，仅Go可访问原始Admin/signup/otp/resend；客户端SUPABASE_URL指向Go兼容网关，禁止暴露可绕过网关的Auth源站。网关白名单仅verify、token的refresh_token grant、logout、只读user/settings/JWKS；其他路径和方法默认拒绝，不注入管理员key。生产不公开password grant；密码有效性测试直连隔离内部Auth。保持用户UUID，旧session/issuer兼容或要求重新登录，不能用新账户替换。

## GET /v1/me/bootstrap（Bearer）

校验签名/issuer/audience/expiry，可信Auth email_confirmed_at及users准备状态；200 {user:{id,display_name},email_verified:true}才允许原应用登录成功流程。未验证403 EMAIL_UNVERIFIED；资料恢复中503 PROFILE_PENDING；无效session401。旧已验证用户保留原id及display_name，不以metadata覆盖。恢复中可查询而不可绕过业务路由门禁。

## 限流/日志/密码有效性验收

注册POST按IP每分钟10次，按规范化邮箱每小时5次；冷却/桶在查存在性之前统一处理，参数上线前量测但不得取消。反向代理、APM、异常跟踪与GORM logger均不记录请求body或秘密header。

必须证明新密码注册后仍能通过Auth内部密码校验（仅自动集成测试，无新增密码登录UI）；同一邮箱并发/重复/改用户名/改密码注册不影响原凭据，包含未确认身份。执行Admin create→resend signup→verify email→原密码认证链，以及“去OTP登录/旧客户端”路径；后者若会清密码则部署门禁失败，不能降级测试。
