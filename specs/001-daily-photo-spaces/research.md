# 技术调研与决策

日期：2026-10-29。用途：为 spec.md 的 FR-001–FR-023 提供实施依据。以下为设计决策，不代表已安装或通过真机验证。

## 1. 客户端与共享代码

**Decision**：Flutter 3.47.0 stable 作为拟定可复现基线，使用随附 Dart；最低 iOS 15、Android API 24。首次 bootstrap 固定 SDK 完整版本、依赖解析结果及工具镜像摘要，禁止使用浮动 latest。客户端使用 photo_manager、workmanager、flutter_map、http、supabase_flutter、flutter_secure_storage（令牌安全存储由移动端实现 TokenStore 端口注入 api_client）；Flutter 内置 ChangeNotifier 与 Navigator 管理少量页面状态和路由，不额外引入状态框架。

**Rationale**：同一 Flutter 应用维护两端，少量功能采用显式状态控制；Dart SDK 随 Flutter 配套，不独立升级。官方平台支持表以 Flutter 3.47 为基准列出最低 iOS 15 / Android 24。

**Alternatives considered**：分别维护原生客户端增加重复；引入额外应用状态框架尚无必要。

来源：[Flutter archive](https://docs.flutter.dev/install/archive)、[平台支持](https://docs.flutter.dev/reference/supported-platforms)。最低版本还须用最终插件解析结果执行构建验证，若需提高门槛必须记录产品影响。

## 2. pnpm + Dart 双工作区与 Makefile

**Decision**：pnpm 固定 11.3.0（本机已检测版本），Node 24 LTS 为工具运行基线（本机当前为 Node 22.22.3，须先升级）；Dart Pub workspace 管理 mobile、api、domain、api_client、design_system。各 Dart 项目添加仅用于编排的 package.json 包装脚本。根 Makefile 调度 pnpm 脚本，脚本调用 flutter/dart，根 pubspec.lock 与 pnpm-lock.yaml 各自管理生态依赖。

**Rationale**：pnpm 不解析 Dart 依赖；Pub workspace 提供共享解析。依赖图由 domain → api_client/design_system → mobile 及 domain → api 表达，构建包装脚本依同一显式 DAG 排序，不假设 pnpm 能推断 pubspec 依赖。

**Alternatives considered**：仅 pnpm 无法管理 Dart；增加 Melos/Turborepo 对当前五个单元无必要。

来源：[Pub workspaces](https://dart.dev/tools/pub/workspaces)、[pnpm workspace](https://pnpm.io/workspaces/)。

## 3. 服务端、身份与存储

**Decision**：单一 Dart Shelf 服务承载业务 REST API 和可重入清理 worker；PostgreSQL 保存空间和分享状态，Supabase 提供 Auth 邮箱验证码登录、PostgreSQL 和私有 Storage。客户端只直连 Auth；照片与业务数据经 Dart API。服务端使用 postgres 连接池、supabase Storage SDK、image 进行图片规范化。Supabase CLI 作为 pnpm 开发依赖启动本地 Auth/DB/Storage；不新增独立 TypeScript 业务服务。

**Rationale**：保留全 Dart 业务并共享 domain 的时间/坐标规则；托管身份避免自建密码系统。JWT 必须校验签名、issuer、audience 和过期，使用 Auth JWKS；本地旧签名配置通过 Auth 用户验证端点校验，禁止仅解码 token。数据库访问角色仅服务端持有，应用表不向匿名或移动端角色开放直接读写；桶私有且禁止客户端直接下载或生成签名读取链接。

**Alternatives considered**：Firebase 可行但不如关系事务直观；客户端直连存储难满足退出即时撤权。当前不引入 Redis、消息队列或微服务。

来源：[Shelf](https://pub.dev/packages/shelf)、[postgres](https://pub.dev/packages/postgres)、[Supabase Dart](https://pub.dev/packages/supabase)、[JWT](https://supabase.com/docs/guides/auth/jwts)、[邮箱 OTP](https://supabase.com/docs/guides/auth/auth-email-passwordless)、[本地开发](https://supabase.com/docs/guides/local-development)。

## 4. 原子名额、模式切换与重试

**Decision**：最终发布事务锁定长期存在的 member_share_state 行，再校验当前成员身份、settings_revision、自动模式/暂停状态、attempt 状态和 last_published_at + 24h。服务端时间写入 published_at/expires_at；幂等键属于 user+space。离开仅停用 membership，不删除名额行。自动客户端在上传前重查本地权限与相簿选择，变动即取消旧 attempt；服务端按 revision 拒绝过时提交。

**Rationale**：排除跨设备并发、换模式绕过、重试重复发布。图片传输与规范化在事务外完成；失败清理孤儿对象，不长时间持有数据库锁。

**Alternatives considered**：按日历日期唯一索引无法表达连续 24 小时；仅客户端计时无法防跨设备重复。

来源：[PostgreSQL 行锁](https://www.postgresql.org/docs/18/explicit-locking.html)。

## 5. 168 小时到期与撤权

**Decision**：所有照片列表、位置和媒体 GET 都检查数据库当前时间小于 expires_at 及当前成员关系；媒体经鉴权网关返回，Cache-Control: private, no-store，不提供永久或预签名读取 URL。后台每分钟领取 `eligible_at` 到期的 DeletionJob，幂等删除源共享副本与缩略图；失败持续重试，最老积压超过 5 分钟告警。Storage 生命周期仅兜底。

**Rationale**：七天边界拒读不依赖清理任务成功；退出立即影响新读取。对象物理删除是异步操作，不能承诺在边界同一毫秒完成。正常运行目标为到期后一分钟内清理，失败保留不可访问的删除任务直到成功。以此落实 FR-012 的即时不可访问和最终物理清除，发布验收必须同时测量两者。

离线客户端仅保留内存媒体及必要临时文件，不建立可离线打开的照片库；以前台单调计时器与 server_now 的时间锚执行到期隐藏。冷启动或无法建立可信时间锚时离线不展示媒体，设备改时不能延长寿命。已离开网络的第三方截图和已发送字节无法撤回，符合 spec.md 范围。

**Alternatives considered**：短签名 URL 在退出后仍可被复用；仅定时任务或对象生命周期不能确保即时拒读。

来源：[私有桶](https://supabase.com/docs/guides/storage/buckets/fundamentals)、[存储访问控制](https://supabase.com/docs/guides/storage/security/access-control)、[对象生命周期](https://docs.aws.amazon.com/AmazonS3/latest/userguide/object-lifecycle-mgmt.html)。

## 6. 照片来源与后台运行

**Decision**：photo_manager 枚举相簿及已授权图片，分页收集唯一 asset ID，按唯一集合等概率选取，避免逐相簿抽样偏置。手动模式可从全部已授权相册选图。前台恢复、网络恢复和 workmanager 回调进入同一调度器；后台执行仅为尽力，手动模式永不代发，错过多轮仅尝试一次。

**Rationale**：iOS 调度启动时间和 Android Doze 都可能推迟任务；用户已接受等待恢复。GPS 来自拍摄元数据；Android 如需 ACCESS_MEDIA_LOCATION 必须解释为读取照片位置，不申请 ACCESS_FINE_LOCATION 或持续定位。相册云端资产不可取时显示失败并恢复重试，不偷偷改用其他来源。

**Alternatives considered**：定时器不能唤醒被挂起进程；预上传候选被用户规则排除。

来源：[photo_manager](https://pub.dev/packages/photo_manager)、[Workmanager](https://docs.page/fluttercommunity/flutter_workmanager)、[Apple BGTaskRequest](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate)、[Android 周期任务](https://developer.android.com/reference/androidx/work/PeriodicWorkRequest)、[Android 拍摄位置权限](https://developer.android.com/training/data-storage/shared/media)。

## 7. 地图、拍摄位置与隐私

**Decision**：flutter_map + 商用可配置栅格瓦片服务，开发基线 MapTiler，保留提供方 attribution。不使用公共 OSM 瓦片作为生产保障，不引入设备实时定位。部署配置包含 tile URL、公用受限 key 和 attribution；生产地区网络、许可与预算须在发布前验证，不改变已选 API 与交互。

标记采用白底黄色描边的照片圆点；同屏重叠按屏幕距离聚合，点击展开列表，完全同坐标亦可逐张查看。时间线和地图共享 photo store、有效期过滤与刷新逻辑，时间线分页，地图按 bbox 分页取全，禁止仅显示时间线已加载的第一页。

**Rationale**：自定义 Flutter marker 适合百张级照片。照片位置单独保存；上传前在设备去除 EXIF/GPS，HEIC 等转换为 JPEG；服务器重解码并以全新像素图重编码、移除 EXIF/XMP/IPTC，生成同样无元数据的缩略图。仅通过显式 location 字段共享位置。关闭位置后不可通过原文件恢复 GPS。

**Alternatives considered**：MapLibre 矢量更适合复杂地图样式，但此阶段无必要；上传原始带 GPS 字节会绕过位置开关。

来源：[flutter_map marker](https://docs.fleaflet.dev/layers/marker-layer)、[flutter_map tile](https://docs.fleaflet.dev/layers/tile-layer)、[OSM 瓦片政策](https://operations.osmfoundation.org/policies/tiles/)、[MapTiler Flutter](https://docs.maptiler.com/flutter/)、[image](https://pub.dev/packages/image)。

## 8. 设计与验证

**Decision**：design_system 包统一颜色、字号、间距和圆角。初始 token：surface #FAFAFA、text #171717、secondary #737373、marker #F4D92C；space 4/8/12/16/24/32；卡片圆角 28、浮层 24、按钮胶囊；可点击目标至少 48 逻辑像素。正常文字对比不足时使用更深颜色，不为复刻灰色而牺牲可读性。地图浮控件白底，提交主按钮近黑底。

**Rationale**：对应宪章双参考图，且能在不同尺寸、中文放大及安全区域验收。不复制骑行、扫码、语音等示例功能。

**Alternatives considered**：每页独立样式会产生漂移；强制时间线瀑布流影响时间顺序。

## 研究完成与实施风险

所有架构选择已有决策，无未解决澄清。尚待实施验证：最终插件锁版本、真机相册权限与 HEIC 导出、地图网络可用性、物理删除延迟及签名配置。这些是验收任务，不是已通过结果。pnpm 11.3.0 与 Docker 命令可发现；本机 PATH 未发现 Flutter/Dart，Node 22.22.3 低于基线，Flutter 3.47.0 的可获取性尚未验证，均须先安装/验证再开始实施。
