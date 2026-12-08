# Tasks: 邮箱注册与密码登录

**依据**　[规格](spec.md) · [实施计划](plan.md) · [研究](research.md) · [数据模型](data-model.md) · [认证接口](contracts/registration-api.md) · [校验契约](contracts/validation.md) · [验收指南](quickstart.md)

所有任务从待执行开始。历史 `validation/` 记录用于核对基线。源码恢复后优先在现有模块内修改，清单中的源码路径为实施落点。若恢复出的同职责文件路径不同，在 T001 记录实际路径并更新对应任务。`[P]` 表示满足所列前置依赖后可并行。

## Phase 1 · 恢复基线

- [ ] T001 找回 002 历史验收对应的完整 Go、Flutter、公共包、共享契约、数据库迁移和 Docker 源码。恢复 `apps/api/`、`apps/mobile/`、`packages/`、`contracts/registration/`、`supabase/`、`deploy/` 及对应锁文件，在 `specs/002-user-registration/validation/builds.md` 追加来源提交、实际路径和仍缺失的文件。无法确认完整基线时记录阻塞。
- [ ] T002 通过 `Makefile` 重跑工具链、依赖、工作区和既有照片业务基线。核对 Flutter、Dart、Go、GORM、Node、pnpm、固定 Auth 镜像、会话格式及 iOS 15+/Android API 24+，把命令、环境与结果追加到 `specs/002-user-registration/validation/builds.md`。

## Phase 2 · 共享基础

- [ ] T003 [P] 在 `contracts/registration/validation-cases.json` 和 `contracts/registration/unicode/manifest.json` 固定 Unicode 15.0.0、Emoji 15.0、来源和校验和，补齐非法 Unicode、空值、边界、复合字符、邮箱点号与加号及密码确认样例。
- [ ] T004 [P] 在 `supabase/migrations/` 编写版本化前向迁移。预检规范化邮箱冲突与旧资料完整性，碰到冲突中止并保留数据。应用资料满足“`users.id` 对应 Auth UUID，`display_name` 为校验后的用户名。使用 `text`，用户名允许重名”。解除旧码点上限并保留非空约束，同时添加注册意图与幂等请求的唯一约束和索引。
- [ ] T005 [P] 在 `apps/api/internal/auth/provider.go` 封装私网 Auth 管理员创建、可信身份查询和密码认证。在固定 Auth 镜像验证 `email_confirm: true` 启用密码认证且零邮件，并确认 72 字节边界及合法密码均被接受。仅管理员可写注册关联标记，邮箱启用标记不用于授权。
- [ ] T006 [P] 在 `apps/api/internal/http/auth_middleware.go` 复用匿名入口限流与脱敏。注册和登录按来源及规范化邮箱在身份查询前限流，支持 `Retry-After`，重启后限流仍有效。认证响应设置 `no-store`，日志与指标排除两类密码、会话和敏感头。
- [ ] T007 [P] 在 `apps/api/internal/validation/registration.go` 实现 Go 权威四字段校验并运行 T003 共同样例。邮箱按固定空白表裁剪、ASCII 且总长≤254、本地部分 1–64、域名至少两标签且各 1–63，完整地址小写且保留点号与加号。用户名按扩展字素簇计 2–30，允许标准组合 Emoji，禁止孤立不可见或控制字符。密码至少15个Unicode码点且UTF-8≤72字节，禁止Cc，保持原样。确认密码非空且逐序列一致。检查固定版 GraphemeBreakTest。依赖 T003。
- [ ] T008 [P] 在 `packages/domain/lib/src/registration_validation.dart` 和 `packages/domain/test/registration_validation_test.dart` 实现与 Go 相同的校验、计数、归一和错误优先级，跑同一份 T003 样例与固定版 GraphemeBreakTest。依赖 T003。
- [ ] T009 在 `apps/api/internal/registration/store.go` 通过 GORM 实现注册意图与幂等请求。注册意图包含“规范化邮箱、首个已受理用户名、随机关联标记、可空 Auth UUID、状态、租约版本、时间戳。邮箱键唯一，关联标记唯一”。幂等记录包含“随机键、对应规范化邮箱和用户名、意图引用、有效期”。同键同输入推进意图，同键改邮箱或用户名返回冲突。密码、确认密码或完整请求体均不落库。依赖 T004。

## Phase 3 · US1 填写资料完成注册（P1）

**目标**　从登录入口完成四字段无邮件注册，再用注册密码登录同一账户。

**独立验收**　iOS 和 Android 各用新邮箱注册。核对 SMTP 增量为零、完成页可前往登录、登录后 UUID 和用户名与注册记录一致。旧密码仍能进入原空间。未知邮箱与错密码同提示，断网可重试。

- [ ] T010 [P] [US1] 在 `apps/api/internal/http/auth_contract_test.go` 编写注册、密码登录、资料未就绪、会话刷新和既有凭据保留的契约测试。断言新账户和已有账户统一返回“可前往登录”，注册响应无会话。
- [ ] T011 [P] [US1] 在 `apps/mobile/integration_test/registration_login_test.dart` 编写注册到登录流程，覆盖返回登录、四字段必填、独立显隐、零邮件和同一身份。
- [ ] T012 [US1] 在 `apps/api/internal/registration/service.go` 先持久化意图和关联标记，再创建 Auth 身份。按 UUID 以仅创建方式保存资料，与资料就绪状态同事务提交。既有账户沿用原 UUID、凭据和用户名，状态收敛到同一完成响应。
- [ ] T013 [US1] 在 `apps/api/internal/http/registration_handler.go` 接通注册 POST，将验证与恢复结果映射至契约状态。按 TLS、8 KiB 上限、严格 JSON 和字段错误处理请求，成功仅返回完成状态与文案。依赖 T012。
- [ ] T014 [P] [US1] 在 `apps/api/internal/http/login_handler.go` 和 `apps/api/internal/auth/session.go` 接通密码登录。邮箱按身份规则归一，非空密码原样交给 Auth。统一未知邮箱和错密码的 401。认证后核对 UUID 及资料就绪才交付会话。会话刷新、bootstrap 和业务路由保留签名及资料门禁，空间访问继续核对成员权限。迁移依赖 `email_verified` 的消费者。
- [ ] T015 [P] [US1] 在 `packages/api_client/lib/src/registration_api.dart` 和 `packages/api_client/lib/src/login_api.dart` 实现匿名注册和密码登录客户端，解析字段错误和现有会话字段，并传递超时、待恢复与限流结果。
- [ ] T016 [US1] 在 `apps/mobile/lib/screens/register_screen.dart` 和 `apps/mobile/lib/auth/registration_controller.dart` 接通四个必填字段、独立显隐、粘贴及密码管理器填充、完成页和返回登录。默认隐藏两个密码框，提交校验 T008 规则，完成或销毁清空两项密码。依赖 T015。
- [ ] T017 [P] [US1] 在 `apps/mobile/lib/screens/login_screen.dart` 和 `apps/mobile/lib/auth/auth_controller.dart` 用邮箱、密码替换 OTP 表单，保留注册入口、默认隐藏密码和网络错误重试。完整成功后使用现有安全会话存储，显示原 UUID 的用户名并进入应用。依赖 T015。
- [ ] T018 [US1] 在 `deploy/auth-gateway/` 和 `apps/api/internal/http/` 停用旧 OTP、验码、注册重发与公开 signup/password grant，保留刷新、退出及所需读取能力。停用旧邮件任务并通过 `supabase/migrations/` 保存可恢复的非敏感意图。仅凭可信 UUID 与关联证据接续旧意图。依赖 T013、T014、T017。

## Phase 4 · US2 发现并修正输入错误（P1）

**目标**　双端字段规则一致，用户能定位并修正问题。

**独立验收**　用共同样例逐一测试四字段空值、非法格式、上下界、组合 Emoji 和密码联动。界面错误在 300 ms 内更新，本地无效输入零创建请求，直接提交无效数据也被 Go 拒绝。

- [ ] T019 [P] [US2] 在 `apps/api/internal/http/registration_validation_test.go` 验证严格请求和共同校验样例，区分 400、413、422。确认绕过界面提交无效字段不会调用 Auth，错误只返回字段和错误码。
- [ ] T020 [P] [US2] 在 `apps/mobile/test/screens/register_screen_test.dart` 覆盖首次无错误、失焦反馈、首错聚焦、重新输入与密码确认联动、放大和键盘下可访问性及零无效请求。
- [ ] T021 [US2] 在 `apps/mobile/lib/screens/register_screen.dart` 实现编辑前可查规则、逐字段触发和首错聚焦。联动检查确认密码，错误带文字且与字段语义关联，滚动保持错误和主按钮可达。把 422 字段错误映射到对应控件。依赖 T016、T019、T020。

## Phase 5 · US3 处理重复邮箱与注册失败（P2）

**目标**　重复请求和故障可恢复，原始身份和资料保持一致。

**独立验收**　用既有邮箱、大小写并发、断网、超时、重启和资料写入失败验证：始终最多一个身份，原密码与用户名保持一致。重开表单后重填密码可继续原意图。

- [ ] T022 [P] [US3] 在 `apps/api/internal/registration/recovery_integration_test.go` 用真实 Auth 和 PostgreSQL 检查大小写并发、Auth 未创建、创建响应丢失、资料事务失败、超时重试和重启。核对 UUID、原密码、原用户名及资料就绪会话门禁。
- [ ] T023 [P] [US3] 在 `apps/mobile/test/auth/registration_controller_test.dart` 覆盖单请求在途、断网、结果未知、待恢复、离开后清密码、重填续办、同键重试与修改非敏感输入换键。
- [ ] T024 [US3] 在 `apps/api/internal/registration/service.go` 和 `apps/api/internal/registration/store.go` 完成有界租约恢复。短事务锁意图，外部调用在事务外，提交核对租约版本。查询可信标记加邮箱，确认 UUID 后仅补同一账户资料。确认尚未创建时才用本次内存密码继续，响应未知时保持可恢复。依赖 T012、T022。
- [ ] T025 [P] [US3] 在 `apps/mobile/lib/auth/registration_controller.dart` 和 `apps/mobile/lib/screens/register_screen.dart` 区分明确网络错误与结果未知，允许按原键完整重提。并发点击只发一次，返回时保留邮箱、用户名和键，密码仅留当前页面、退出及重启清空。修改邮箱或用户名后生成新键。依赖 T021、T023，可与 T024 并行。

## Phase 6 · 联调与发布验收

- [ ] T026 [P] 在 `apps/api/Dockerfile`、`apps/api/.dockerignore`、`deploy/` 和 `Makefile` 补齐本机交付和按服务选择的镜像构建。多阶段构建、固定基础摘要、非 root、运行时配置、私网访问依赖、可配置端口、健康与就绪检查。按计划配置初始资源上限和重启策略。
- [ ] T027 [P] 通过 `Makefile` 重跑格式、静态分析、测试、race、真实依赖集成、工作区构建和网关检查。覆盖已有照片、地图、空间、邀请和清理任务。将结果追加到 `specs/002-user-registration/validation/registration.md` 与 `specs/002-user-registration/validation/recovery.md`。
- [ ] T028 在 `deploy/` 及现有镜像构建脚本 `scripts/image.mjs` 实现并验证分离迁移与候选切换。记录摘要、源码、目标架构和可重取位置。用交付镜像验证真实依赖、鉴权、到期清理、重启持久化及优雅停止。验证候选失败保留上一成功版本。依赖 T026、T027。
- [ ] T029 在 `deploy/` 实施按项目和服务标签收尾。候选及切换后的端点通过健康、就绪和持久数据检查后，先删除已替换的运行及停止容器，再删除被替换且无其他引用的镜像版本。保留依赖、其他项目及持久卷。核验按摘要重取或重建和结构兼容性，在 `specs/002-user-registration/validation/builds.md` 记录清理前后清单及回滚验证。依赖 T028。
- [ ] T030 [P] 在 iOS 和 Android 分别执行 `specs/002-user-registration/quickstart.md` 设备矩阵，在 `specs/002-user-registration/validation/visual.md` 记录 200% 字体、读屏、键盘、安全区、自动填充及截图。在 `specs/002-user-registration/validation/performance.md` 记录 90% 两分钟、95% 五秒、300 ms 字段反馈的样本与结果。在 `specs/002-user-registration/validation/security.md` 记录凭据未进入日志或持久化及重启后无恢复。依赖 T028。
- [ ] T031 通过 `Makefile` 分别生成签名 IPA 和 AAB，在 `specs/002-user-registration/validation/builds.md` 记录平台、签名配置来源、命令、产物与阻塞。依赖 T029、T030。

## Dependencies & Execution Order

- T001 → T002 → 共享基础。T003 启动后安排共享样例，待完成即可并行 T007/T008。T004 完成后可推进 T009。
- 共享基础 → US1。T010/T011 可并行，随后 Go 注册链 T012/T013 可与密码登录 T014、Dart 客户端 T015 并行。T015 完成后 T016/T017 可并行，T018 收口入口。
- T019/T020 可先独立准备验收，US2 的界面接入依赖 T016。US3 的 T022/T023 可并行准备，后端 T024 依赖注册服务，客户端 T025 依赖 US2 表单。两侧恢复实现互不编辑同一文件。
- 三条故事通过后开始联调。T026/T027 可并行。T028 完成后，T029 的部署收尾与 T030 的设备验收可并行，二者汇合到 T031。

## Implementation Strategy

先完成基线和共享基础，交付 US1 供独立验收。该 MVP 包括无邮件注册、完成后进入密码登录、同一身份与用户名校验。随后交付 US2 的可访问校验反馈和 US3 的故障恢复。三条故事及 Docker、双平台、签名门禁通过后方可验收发布。
