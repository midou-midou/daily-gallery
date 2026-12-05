# REST 与媒体契约 v1

Base URL：`/v1`；除健康检查外均需 `Authorization: Bearer <Auth access token>`。验证码获取/校验由 Supabase Auth SDK 完成，业务 API 不处理密码。JSON 使用 snake_case，时间 RFC3339 UTC。响应含 server_now 与 request_id；错误形如 `{error:{code,message,details},request_id,server_now}`。

## 空间与邀请

| 方法/路径 | 输入 | 输出/约束 |
| --- | --- | --- |
| GET /health | 无 | 200 status，不返回秘密 |
| GET /spaces | 无 | 当前用户 active 空间集合 |
| POST /spaces | name | 201 Space + owner membership；空/超长名称422 |
| GET /spaces/{space}/members | 无 | active 成员 id/display_name/role |
| GET /spaces/{space}/invite | 无 | owner only，当前 code/link/generation，no-store |
| POST /spaces/{space}/invite/reset | 无 | owner only，新 code/link；旧 generation 失效 |
| POST /memberships/join | token 或 code（二选一） | 200 membership；重复加入幂等；错误邀请统一404 INVITE_INVALID |
| DELETE /spaces/{space}/membership | 无 | 204，退出本人并作废未发布尝试；owner 返回409 OWNER_CANNOT_LEAVE |

邀请码输入去空格并转大写；服务端 token/code 哈希匹配，重置与加入事务锁定同一邀请行，重置提交后旧凭据不得建立新成员关系；按账户+IP 限流（初始每分钟5次失败，429含 retry_after）；不向非成员返回空间照片或成员详情。邀请链接使用部署时配置的 HTTPS 域名 `/join/<token>`；已安装通过 Universal/App Links 进入确认，未安装网页引导安装并保留可复制邀请码。不依赖任意自定义 scheme 自动授予身份。

## 设置与发布

| 方法/路径 | 输入 | 输出/约束 |
| --- | --- | --- |
| GET /spaces/{space}/sharing | 无 | 本人 mode/paused/auto_location/revision/last_published_at/next_share_at/last_error/last_content_digest |
| PATCH /spaces/{space}/sharing | expected_revision, mode?, paused?, auto_location?, sources_changed? | 新 revision；冲突409 SETTINGS_CHANGED；sources_changed 仅通知变更，不上传相簿 ID |
| POST /spaces/{space}/attempts | Idempotency-Key header; mode, settings_revision, source_fingerprint, source_content_digest | 201 attempt；已成功键返回200 result；名额不足409 NEXT_SHARE_NOT_READY + next_share_at |
| PUT /spaces/{space}/attempts/{id}/content | JPEG/PNG bytes; Content-Type; checksum header | 200 status=uploaded；20MiB/50MP限制，错误413/422；不返回可读存储 URL |
| POST /spaces/{space}/attempts/{id}/complete | location:null 或 {lat,lng,source}, expected_revision | 201 Photo；幂等已完成200原Photo；须校验成员/模式/revision/名额/对象 |
| DELETE /spaces/{space}/attempts/{id} | 无 | 204取消；published不回滚，409 ALREADY_PUBLISHED |

未完成 attempt 最多存活1h，过期410 ATTEMPT_EXPIRED。所有写入校验 path space 与 attempt owner；自动上传 auto_location=false 时显式位置必须为空，否则422 LOCATION_NOT_CONSENTED。手动预览确认选择位置不需要开启自动位置开关。设备撤权/改来源先取消本地任务并同步 revision，再重试，不能提交旧来源。

source_content_digest 使用 [data-model.md](../data-model.md) 定义的source-sha256-v1（原始资源文件SHA-256，64位小写十六进制），初次last_content_digest为null。摘要仅本人sharing端点可读，发布成功事务更新，失败/模式切换/退出重加不得重置；不返回给其他成员或Photo DTO。它不替代content上传checksum，也不作为服务端鉴权凭据。相同原文件跨设备应排除上一张，改变编码的文件按不同资源处理。

## 照片与地图

| 方法/路径 | 输入 | 输出/约束 |
| --- | --- | --- |
| GET /spaces/{space}/photos | limit(1–100,默认30), cursor? | items:Photo[],next_cursor,server_now；仅有效照片、按 published_at/id 倒序 |
| GET /spaces/{space}/map-photos | bbox=west,south,east,north, limit(≤100),cursor? | 同 Photo 投影但仅有位置，含 next_cursor；跨日期变更线拆成两个 bbox，客户端按 id 去重 |
| GET /spaces/{space}/photos/{id} | 无 | 当前成员+有效期，200 Photo，否则404 PHOTO_UNAVAILABLE |
| GET /spaces/{space}/photos/{id}/media | variant=display/thumbnail | 200图片字节，private,no-store；每次检查成员与 expires_at，不302跳转直链；过期404 |
| PATCH /spaces/{space}/photos/{id}/location | expected_version, location:null 或坐标对象 | author only且未到期；200新Photo，409 VERSION_CONFLICT；清除位置地图同步移除 |

Photo 字段：id,space_id,author{id,display_name},mode,published_at,expires_at,width,height,location?,version,media_path,thumbnail_path。不返回对象key、源 asset ID 或文件GPS。空集合200，不把“没有定位照片”当错误。Photo 行在对象物理删除成功后移除；此后的详情、媒体和位置请求统一 404 PHOTO_UNAVAILABLE。

cursor 为不透明、与空间/bbox/查询类型绑定的已签名游标。客户端取完当前视口全部页后方可声明标记完整；请求被新的空间/视口替代时取消旧请求。服务端过滤时间总是本次请求时刻，分页期间到期内容客户端也立即剔除。

## 权限及错误

401 AUTH_REQUIRED/TOKEN_EXPIRED；403 FORBIDDEN 用于已确认空间内权限不足；非成员空间与媒体统一404，避免枚举。409用于名额、revision、version、已发布冲突；422无效参数/不可解码；429限流；503依赖不可用。不能因 Storage/worker 故障回退为公开桶。

退出完成后的新请求必须拒绝；请求已发送给设备的字节无法撤回。客户端以本地退出立即关闭详情和清空照片状态；服务器不得让旧 URL 绕过新请求鉴权。到期边界同理，展示端以 expires_at 停止显示。

## 必测契约

两个账户同空间分别可发一张；同账户并发complete只一成功；离开重加不能绕过24h；暂停/revision变更阻止旧自动attempt；不同空间独立。168h前后两页+媒体边界一致，退出后相同媒体路径拒绝；auto_location=false时手动确认带位置仍成功，自动带位置返回LOCATION_NOT_CONSENTED；关闭/移除位置时媒体解析零GPS；旧邀请两形式同步失效。
