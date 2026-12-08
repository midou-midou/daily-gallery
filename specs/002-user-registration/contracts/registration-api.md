# 邮箱注册与密码登录接口

请求使用 TLS、UTF-8 JSON，响应为 `Cache-Control: no-store`。认证请求体上限 8 KiB。错误返回 `error.code`、适用的 `field_errors` 和 `request_id`，禁止回显凭据、原始 Auth 错误或敏感请求头。

## POST /v1/auth/registrations

匿名调用，`Idempotency-Key` 为 UUID。请求为 `email`、`username`、`password` 和 `password_confirmation` 四个字符串。服务端按[校验契约](validation.md)检查完整请求，格式错误返回 400，体积超限返回 413，字段错误返回 422。

| 响应 | 语义 |
|---|---|
| `200 {"status":"completed","message":"可前往登录"}` | 新账户和资料就绪，或已有可用账户。两者使用相同状态、结构及文案。响应不含身份标识、会话或邮件动作。 |
| `202` / `REGISTRATION_PENDING` | 请求仍在处理或结果待确认。客户端显示可恢复状态并允许原键重试。 |
| `409` / `IDEMPOTENCY_KEY_REUSED` | 同键的规范化邮箱或用户名与先前请求不同。 |
| `429` / `RETRY_LATER` | 访问过频，按 `Retry-After` 重试。 |
| `503` / `REGISTRATION_UNAVAILABLE` | 服务或资料暂时不可用，允许重试。 |

超时无法确认响应时，客户端提示结果未知，保持幂等键并允许完整重提。返回表单时只还原邮箱、用户名与请求键。改变前两项生成新键。重复提交不更新已建立的密码或用户名。已存在账户与新账户共享终态，限流在身份查询前统一执行。以同一结构呈现任何待恢复状态，避免返回内部阶段或身份存在标记。

## POST /v1/auth/login

匿名请求仅含 `email` 和 `password` 字符串。邮箱用注册使用的身份归一规则，非空密码按原样交由 Auth 校验。注册密码强度与长度规则不套用到登录。

| 响应 | 语义 |
|---|---|
| `200` | 返回与现有 Auth 客户端兼容的会话字段 `access_token`、`refresh_token`、`token_type`、`expires_in` 和应用资料 `user: {id, display_name}`。 |
| `400` / `INVALID_REQUEST` | 请求无法解码或必填字段缺失。 |
| `401` / `INVALID_CREDENTIALS` | 不存在的邮箱、错误密码统一显示“邮箱或密码不正确”。 |
| `429` / `RETRY_LATER` | 遵守 `Retry-After`。 |
| `503` / `AUTH_UNAVAILABLE` | 认证服务不可用，显示可重试状态。 |
| `503` / `PROFILE_PENDING` | 正确凭据对应的应用资料未就绪，允许重试。响应不交付会话。 |

客户端收到完整成功响应后，使用既有安全存储保存会话并进入应用。网络错误提示检查网络并允许重试。

## 现有会话与业务访问

Bearer 路径继续验证签名、issuer、audience、expiry 和资料就绪。 `GET /v1/me/bootstrap` 返回现有 `user: {id, display_name}`，历史 `email_verified` 字段如有调用，迁移消费者后移除。刷新会话同样检查资料就绪。继续在照片与空间路由校验 UUID 和成员权限。Go 公共网关仅开放所需会话刷新、退出和读取能力，Admin、原始 signup、公开 password grant、OTP、校验和重发入口均被阻断。旧 OTP 客户端需要更新到密码登录版本。

注册和登录沿用统一的持久限流基础设施。以规范化邮箱、来源等维度限制滥用，验证正常会话流与回归。日志、计量及异常跟踪排除密码、确认密码、敏感头和完整请求体。
