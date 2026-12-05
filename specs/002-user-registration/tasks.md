# Tasks: 邮箱密码注册与表单校验

**Input**: `specs/002-user-registration/` 内 spec.md、plan.md、research.md、data-model.md、contracts/、quickstart.md。
**Prerequisites**: 遵循宪章2.1.0；本次Go迁移及私网Auth网关为计划明确前置，不允许回退为Dart新增注册。
**Tests**: 规格包含明确验收和跨语言/双平台验证要求，故列出对应测试；未要求额外TDD流程。先定义风险测试，场景运行与通过安排在相应故事验收任务，不把尚不能运行的测试定义当通过。
**Organization**: Setup→Foundational→US1(P1)→US2(P1)→US3(P2)→交付验证。已有基础能力仅改必要部分，不重建项目或清空已有数据。

## Format: `[ID] [P?] [Story] Description`

所有任务默认未完成。`[P]`为同阶段共同前置就绪后可并行的独立文件，不授权新代理/聊天；共享入口、公共文件与路由注册串行整合。除[P]外按任务编号顺序执行。每项中的路径均相对仓库根目录，实施前读对应设计。

## Path Conventions

Go服务在 `apps/api/`，Flutter在 `apps/mobile/`，Dart公共包在 `packages/`，跨语言样例在根 `contracts/registration/`，私网部署配置在 `deploy/auth-gateway/`。证据位于本功能 `validation/`；不是已有源码或已完成验收。

## Phase 1: Setup（共享工程准备）

**Goal**: 固定工具链、依赖和迁移基线，不重做既有业务。

**Independent Test**: Go模块可构建，工作区能识别Go与Flutter；旧API路由/数据契约有可执行回归基线。

- [X] T001 在 `.go-version`、`scripts/check-tools.mjs`、`README.md` 固定目标Go1.27.3并检查当前1.26.5差异，保留Flutter3.47.0、Node24.22.2、pnpm11.3.0；安装或工具缺失如实记录，不浮动latest
- [X] T002 初始化 `apps/api/go.mod`、`apps/api/go.sum`、`apps/api/cmd/server/main.go`，固定GORM/PostgreSQL driver、JWT/JWKS及uniseg依赖，建立net/http服务、config、可注入时钟/HTTP/DB接口与测试目录
- [X] T003 在 `scripts/workspace.mjs`、`scripts/bootstrap.mjs`、`apps/api/package.json`、`pubspec.yaml`、`pubspec.lock` 将api切换kind=go并移出Pub workspace，保留pnpm包装和其余4个Dart/Flutter单元；纯Dart共享包不得依赖Go模块
- [X] T004 在 `Makefile`、`package.json`、`scripts/test-integration.mjs` 实现Go format-check/vet/test/test-race/build/dev-api、migrate、image-build/container-smoke入口和PACKAGE=api范围，保持run-ios/run-android与双平台release目标；任何缺工具或失败返回非零
- [X] T005 在 `apps/api/test/compat/routes_test.go`、`apps/api/test/compat/fixtures/` 固化旧Dart API的空间/邀请/分享/地图/媒体响应与数据库夹具、锁顺序及24h/168h语义，使用合成身份与图片，不把旧错误行为当正确契约
- [X] T006 [P] 在 `.env.example`、`apps/api/.dockerignore`、`scripts/check-secrets.mjs` 声明DATABASE_URL/AUTH_INTERNAL_URL/JWKS/receipt key等服务端配置，客户端仅公共网关URL与公开key；禁止请求体、OTP、receipt或管理员key进入日志/镜像
- [X] T007 [P] 在 `contracts/registration/validation-cases.json` 建立共同数据集：email≤254ASCII、本地1–64、域名标签1–63且至少两标签/域名≤253、点号与加号规则；用户名2–30grapheme；密码≥15码点且UTF-8≤72字节、不trim；确认非空且完全一致，覆盖Cc/White_Space/ZWJ/组合字符/非法编码，新增30个家庭Emoji总码点>80合法样本、纯组合标记/零宽/BOM/双向控制拒绝样本；在 `contracts/registration/unicode/manifest.json` 固定Unicode15.0.0/Emoji15.0数据来源与SHA-256及完整GraphemeBreakTest，输出两语言共用版本表

**Checkpoint**: 该阶段的实现与适用验收通过后再推进依赖阶段；缺少工具、设备或凭据明确记录，不能勾选未执行的验收。

## Phase 2: Foundational（共同前置与宪章迁移）

**Goal**: 先满足Go/GORM、Docker、权威校验及受控Auth网络前置，再实现注册故事。

**Independent Test**: 既有业务在Go回归通过；同一样例两语言结果一致；未确认账号无法绕过网关清密码；原Auth源站外部不可达。

- [X] T008 在 `apps/api/internal/database/database.go`、`apps/api/internal/database/models.go`、`apps/api/internal/users/repository.go` 用GORM映射现有users/spaces/memberships/share_states/attempts/photos/invitations/deletion状态，context/timeout/错误显式处理，不启动AutoMigrate、不更改旧UUID/外键；ensureUser仅缺失插入，不每请求覆盖display_name
- [X] T009 在 `apps/api/internal/auth/jwt.go`、`apps/api/internal/auth/membership.go`、`apps/api/internal/http/middleware.go` 迁移签名/issuer/audience/expiry、成员及owner鉴权与错误信封，非成员404；验证状态只从可信Auth用户读取，禁止依赖可写user_metadata
- [X] T010 在 `apps/api/internal/spaces/service.go`、`apps/api/internal/invites/service.go`、`apps/api/internal/http/spaces.go` 迁移列表/创建/成员/退出、邀请码/链接/重置/加入，使用GORM事务保留share-state→membership锁顺序和邀请竞态规则，退出保留每日名额
- [X] T011 在 `apps/api/internal/photos/sharing.go`、`apps/api/internal/photos/attempts.go` 迁移本人设置及begin/upload/complete/cancel，保持原幂等/跨设备24h名额、revision/暂停和自动位置确认；所有读写经GORM，必要原生SQL参数化
- [X] T012 在 `apps/api/internal/photos/repository.go`、`apps/api/internal/photos/routes.go`、`apps/api/internal/storage/media.go` 迁移timeline/map/detail/location/media、稳定游标、像素规范化与私有Storage网关；168h拒读、GPS去除与禁止下载直链不得回退
- [X] T013 在 `apps/api/internal/worker/cleanup.go`、`apps/api/internal/http/router.go` 完成路由注册、GORM清理认领/故障重试/孤儿回收及优雅停止；运行 `apps/api/test/compat/routes_test.go` 真实依赖回归后移除 `apps/api/lib/`、`apps/api/bin/`、`apps/api/pubspec.yaml` 等旧Dart后端并调整引用，不保留第二生产实现
- [X] T014 [P] 在 `packages/domain/lib/src/registration_validation.dart`、`packages/domain/test/registration_validation_test.dart` 实现并验证共同样例的Dart规则与字段码；使用characters/runes/utf8.encode及固定White_Space，按validation.md的Unicode15.0.0/Emoji15.0逐cluster规则和完整分段测试；不一致时用共同数据生成适配器，密码不规范化；包含15/72ASCII、24中文有效和25中文超72字节样例
- [X] T015 [P] 在 `apps/api/internal/validation/registration.go`、`apps/api/internal/validation/registration_test.go` 以uniseg/rune/UTF-8字节及同版属性表实现相同样例规则，执行完整分段测试和RGI序列精确匹配，不以渲染结果判断可见性，邮箱规范化小写但保留点与加号、username可重名；确认不匹配拒绝，不能仅检查@或信任客户端
- [X] T016 在 `apps/api/internal/auth/provider.go`、`apps/api/internal/auth/provider_test.go` 封装内部Admin create指定UUID/email_confirm=false/app_metadata.registration_id、GetUserById、resend signup、验证状态读取及已确认OTP；禁止普通signup重试、旧账户update/upsert，管理员凭据不透传到公共网关
- [X] T017 在 `deploy/auth-gateway/compose.yaml`、`deploy/auth-gateway/README.md`、`scripts/services.mjs` 配置私网自托管Auth/持久卷及唯一Go公共入口，记录镜像版本/摘要、网络/端口/资源/重启、旧身份UUID/密钥/issuer迁移和恢复步骤；不对外暴露Auth/Admin/signup/resend源站，不自动迁移生产数据
- [X] T018 在 `supabase/config.toml`、`supabase/templates/confirmation.html` 固定邮箱确认开启、最短15码点、无字符组合限制、6位OTP/3600s有效期/60s重发，confirmation模板输出Token，保留magic_link模板供已验证登录；升级配置不重置旧用户
- [X] T019 在 `apps/api/internal/auth/code_service.go`、`apps/api/internal/auth/code_limiter.go`、`supabase/migrations/202611100000_auth_code_limits.sql` 先实现仅依赖provider/身份查询的受控发码服务及持久限流，再于 `apps/api/internal/auth/gateway.go`、`apps/api/internal/auth/gateway_test.go` 实现 /auth/v1 白名单：verify、token仅refresh_token、logout、只读user/settings/JWKS；接管旧客户端POST otp，已验证才OTP、未验证只signup resend、未知不建号；其他方法/路径默认拒绝，不依赖后续T026注册handler或registration表；网关与login-code共享code_service，独立测试证明不能绕过清密
- [X] T020 在 `apps/api/Dockerfile`、`scripts/container-smoke.mjs` 完成多阶段非root镜像、固定基础摘要、健康/就绪、运行时秘密和有界终止，Makefile运行将交付镜像及真实DB/Auth；重启不丢名额/清理，记录目标架构与digest

**Checkpoint**: 该阶段的实现与适用验收通过后再推进依赖阶段；缺少工具、设备或凭据明确记录，不能勾选未执行的验收。

## Phase 3: User Story 1 — 填写资料完成注册 (Priority: P1) 🎯 MVP

**Goal**: 实现带完整基础校验的新身份创建、用户名关联和注册邮箱确认闭环，不改旧账户。

**Independent Test**: 新邮箱提交四项→通用受理→收到signup确认码→同UUID完成验证且username保持→bootstrap成功入应用；重复邮箱不能被覆盖。

- [X] T021 [P] [US1] 在 `apps/api/test/integration/registration_happy_path_test.go` 编写真实Auth/DB注册契约场景，断言Admin create→resend signup→verify email→同ID/profile及原密码内部认证有效，30个复杂家庭Emoji完整存储且原用户/外键不变；测试只定义预期可先编写，运行通过在本故事末验收
- [X] T022 [US1] 在 `apps/api/internal/registration/models.go`、`supabase/migrations/202611100001_registration.sql` 建立Intent/Receipt与GORM映射：`email_key ASCII小写邮箱，唯一`、`candidate_user_id UUID，在调用Auth前持久生成，unique`、`requested_username（按规则trim后2–30 grapheme）`；包含nonce/state/lease/timestamps，禁止密码/确认/OTP/body列；同迁移审阅替换users.display_name原80码点CHECK为非空text约束，保留所有旧值/UUID/外键，不截断合法30字形姓名
- [X] T023 [US1] 在 `apps/api/internal/registration/receipt.go`、`apps/api/internal/registration/repository.go` 实现email唯一协调、基本幂等回执与TTL：`token_hash（至少256位随机token的hash）`、`expires_at（24h）`，HMAC确定性重放只存hash/派生版本；新旧邮箱同形receipt，不暴露intent/user/exists，UUID幂等键绑定规范化email/username
- [X] T024 [US1] 在 `apps/api/internal/registration/service.go` 实现 prepared→identity_created→profile_ready→confirmation_requested→completed，既有不同identity→existing_noop；Admin只创建新candidate，注册不更新原密码/username；只调用resend signup发确认邮件，不调用signInWithOtp
- [X] T025 [US1] 在 `apps/api/internal/users/bootstrap.go`、`apps/api/internal/registration/profile.go` 通过GORM OnConflict DoNothing把首次intent username绑定新Auth ID；已有users原名不覆盖、旧用户名原值不追溯强改且按T022已放宽数据库上限；GET /v1/me/bootstrap检查email_confirmed_at非空和profile-ready，未确认403/资料待恢复503，所有业务入口同样阻止绕过
- [X] T026 [US1] 在 `apps/api/internal/registration/routes.go`、`apps/api/internal/auth/login_code.go` 注册匿名POST registrations、GET status、POST resend；login-code仅注册HTTP路由并调用T019已实现的code_service，不重复实现发码/判断/限流逻辑；body≤8KiB、非法/未知/重复JSON键400、字段422、合法统一202/no-store，无session或存在性信息；统一actions=[resend,reenter_form]且确认页始终可重填；注册邮件与登录邮件路径分离
- [X] T027 [US1] 在 `packages/api_client/lib/src/registration_api.dart`、`apps/mobile/lib/auth/registration_controller.dart` 实现匿名注册HTTP与受理/待确认状态，不依赖强制Bearer私有方法；客户端只一项在途，receipt安全存储24h，返回错误不得含输入秘密
- [X] T028 [US1] 在 `apps/mobile/lib/screens/register_screen.dart`、`apps/mobile/lib/screens/login_screen.dart` 接入注册入口和四字段表单、基础validator、两个独立隐藏开关与预览提示；可返回登录，提交合法才发送，UI使用design_system，字段交互完善留US2但MVP不得绕过校验
- [X] T029 [US1] 在 `apps/mobile/lib/screens/registration_verify_screen.dart`、`apps/mobile/lib/auth/auth_controller.dart` 实现signup重发/6位email OTP确认、bootstrap门禁和同session恢复；到确认页前清空密码，已有已验证OTP登录保留但发码改经login-code/网关，未知不自动注册
- [ ] T030 [US1] 在 `apps/mobile/test/auth/registration_happy_path_test.dart`、`apps/mobile/integration_test/registration_test.dart`、`specs/002-user-registration/validation/registration.md` 运行本故事API集成及两端合法注册/密码可见性/未确认拒绝/同ID资料不覆盖测试，记录Auth镜像摘要及内部密码认证断言但不记录密码

**Checkpoint**: 该阶段的实现与适用验收通过后再推进依赖阶段；缺少工具、设备或凭据明确记录，不能勾选未执行的验收。

## Phase 4: User Story 2 — 输入校验与纠错反馈 (Priority: P1)

**Goal**: 在已有注册闭环上完善四字段错误、密码联动、焦点及辅助功能。

**Independent Test**: 所有共同边界样例两语言一致；无效本地输入零请求，绕过页面仍422；修正无需刷新，原密码改变后确认重新报错。

- [X] T031 [P] [US2] 在 `apps/mobile/test/screens/register_validation_test.dart` 定义pristine/blur/submit/touched、首错焦点、密码联动、键盘与字体放大、两个可见性切换及粘贴/自动填充组件场景
- [X] T032 [P] [US2] 在 `apps/api/test/integration/registration_validation_test.go` 定义绕过客户端的样本：非法UTF-8/JSON未配对代理/重复或未知键/非字符串为400 INVALID_REQUEST，body超8KiB为413；可解码空值/长度/格式/Cc/用户名不可见字符/不一致为422字段码；分组断言、零Auth创建及零旧资料更改，复用同一合成数据集
- [X] T033 [US2] 在 `apps/mobile/lib/auth/registration_form_state.dart` 实现四字段touched/errors状态：首次不报错、blur校验、submit全校验、已校验编辑≤300ms更新，原密码变更重验已编辑confirmation，不trim或规范化密码
- [X] T034 [US2] 在 `apps/mobile/lib/screens/register_screen.dart` 整合Form/FocusNode/AutofillGroup/Semantics、中文规则提示、字段文字错误与首错焦点、键盘next/done与滚动布局，独立隐藏开关不清空输入，用户名按grapheme计数并允许重名
- [X] T035 [US2] 在 `apps/api/internal/validation/errors.go`、`packages/domain/lib/src/registration_errors.dart` 对齐REQUIRED/INVALID_EMAIL/EMAIL_TOO_LONG/USERNAME_LENGTH/INVALID_USERNAME/PASSWORD_TOO_SHORT/PASSWORD_TOO_LONG/INVALID_PASSWORD/PASSWORD_MISMATCH，优先空→格式/控制→长度→匹配，不回显值
- [ ] T036 [US2] 在 `apps/mobile/integration_test/registration_validation_test.dart`、`specs/002-user-registration/validation/validation.md` 运行共享样例、两端键盘/读屏/中文放大与错误延迟测试，记录ASCII14/15/72/73、中文24/25及Emoji15/19边界，修正后可提交；运行T031/T032定义的测试

**Checkpoint**: 该阶段的实现与适用验收通过后再推进依赖阶段；缺少工具、设备或凭据明确记录，不能勾选未执行的验收。

## Phase 5: User Story 3 — 重复邮箱、失败与重试 (Priority: P2)

**Goal**: 加强既有基本幂等流程的超时、并发、资料/邮件恢复和保密，保持旧凭据不变。

**Independent Test**: 已验证/未验证邮箱大小写变体、双会话并发、崩溃恢复与重试均不多建或覆盖；离开页密码清空，邮件失败可受控重发。

- [X] T037 [P] [US3] 在 `apps/api/test/integration/registration_recovery_test.go` 定义Auth调用前/外部成功后/资料写入前崩溃、lease竞争、相同和不同幂等键并发、已验证及未验证旧邮箱不同密码重注册、nonce/邮箱不匹配等真实依赖测试
- [X] T038 [US3] 在 `apps/api/internal/registration/recovery.go`、`apps/api/internal/registration/repository.go` 完成有界lease与条件状态更新、GetUserById+服务器nonce核验、原candidate恢复及PROFILE_PENDING补全；同key重提不能因receipt存在短路，先查候选：不存在且租约可领才用当前瞬态密码继续创建，已存在仅恢复资料与邮件且不改密码；外部HTTP不持DB事务，无瞬态密码则等待重填，不持久排队body，不用新密码update
- [X] T039 [US3] 在 `apps/api/internal/registration/rate_limit.go`、`supabase/migrations/202611100002_registration_limits.sql` 用DB事务持久限流：注册IP10次/分钟、email5次/小时；重发60s冷却、receipt/email5次/小时、IP20次/小时；查存在性前统一计数，429含retry_after，重启不可绕过
- [X] T040 [US3] 在 `apps/api/internal/registration/resend_worker.go`、`apps/api/internal/registration/cleanup.go` 实现邮件失败重试只含receipt/intent ID、冷却与24h终止、过期receipt销毁、完成intent最少关联保留；不改既有Auth资料，不把局部重复账户状态作为可枚举错误
- [X] T041 [US3] 在 `apps/api/internal/registration/response_policy.go`、`apps/api/test/integration/registration_enumeration_test.go` 对齐新旧/未确认邮箱202及同形receipt/status语义、统一provider错误与时间侧信道检查；同key/email/username重放同回执，改变email/username409，不存密码指纹，固定5s请求预算
- [X] T042 [US3] 在 `apps/mobile/lib/auth/registration_controller.dart`、`apps/mobile/lib/auth/registration_receipt_store.dart` 完成unknown/网络失败/处理中/可恢复状态、同key原输入重试、24h receipt恢复；确认页无条件提供reenter_form动作，仅恢复email/username/原key/receipt，要求重填两个密码，改email或username则新key；保留尚未离开的当前表单密码供手动重试，离开/去确认页/销毁清密码，不跨重启恢复
- [X] T043 [US3] 在 `apps/mobile/lib/screens/registration_verify_screen.dart`、`apps/mobile/lib/auth/auth_controller.dart` 完成验证码过期/无效、冷却倒计时、资料待恢复与全局依赖失败指引、统一未收到邮件时返回重填说明，不把status accepted轮询误作自动继续创建，旧OTP发码绕行仍走受控网关；未confirmed/profile-ready不得将SDK session存在当成功
- [ ] T044 [US3] 在 `apps/mobile/integration_test/registration_recovery_test.dart`、`specs/002-user-registration/validation/recovery.md` 运行故障注入/并发/重发/密码页面生命周期、原密码与username不变、旧客户端/Auth源站绕行测试；增加身份创建前中断→202→去确认页清密码→返回重填同key→创建成功、以及身份已创建后重填不同密码不得覆盖的恢复闭环；运行T037/T041定义的后端场景，失败门禁不得降级通过

**Checkpoint**: 该阶段的实现与适用验收通过后再推进依赖阶段；缺少工具、设备或凭据明确记录，不能勾选未执行的验收。

## Phase 6: Polish & Cross-Cutting Concerns

**Goal**: 完成所有故事、迁移兼容、Docker与双平台验收证据。

**Independent Test**: SC-001–006和宪章门禁有真实记录；未知或缺环境项不能标完成，不执行生产迁移/部署。

- [X] T045 在 `scripts/verify-workspace.mjs`、`scripts/test-build.mjs`、`.github/workflows/ci.yml` 验证Pub已去api、Go/Dart各工具cwd、锁/校验文件一致、依赖无环、失败传播与公共契约消费者覆盖，CI仅调Make入口，不伪造release通过
- [X] T046 在 `scripts/registration-e2e.mjs`、`Makefile`、`package.json` 接入隔离真实DB/Auth集成及两平台E2E，非生产合成账户清理、连接/worker有界退出；gofmt/vet/go test/race和Flutter检查全部运行
- [X] T047 [P] 在 `specs/002-user-registration/validation/security.md` 汇总反枚举、网关方法/路径绕过、原始Auth端口不可达、同邮箱唯一、旧密码不改、无敏感日志/APM/持久队列证据，并复核body限制、TLS、非root及客户端无管理员key
- [ ] T048 [P] 在 `apps/mobile/integration_test/registration_performance_test.dart`、`specs/002-user-registration/validation/performance.md` 实测SC-001首次2分钟完成率≥90%、SC-003错误≤300ms、SC-005正常网络p95受理/可恢复≤5s；记录样本量、网络/设备，不将邮件延迟算已验证成功
- [ ] T049 [P] 在 `specs/002-user-registration/validation/visual.md`、`specs/002-user-registration/validation/screenshots/` 记录iOS/Android表单/错误/隐藏与可见密码（仅合成值）/确认/空错与放大截图，核对浅色、大圆角、黑白按钮、安全区和读屏；输出证据中遮蔽任何真实秘密
- [X] T050 在 `deploy/auth-gateway/README.md`、`specs/002-user-registration/validation/migration.md` 演练仅测试副本的自托管Auth数据/密钥/issuer及已验证用户UUID迁移、镜像回滚结构兼容、备份恢复和网络策略，明确生产迁移步骤不自动执行，已有照片业务回归结果不丢失
- [ ] T051 在 `specs/002-user-registration/quickstart.md`、`README.md`、`specs/002-user-registration/validation/builds.md` 更新实际可运行命令并逐条执行quickstart、Go交付镜像冒烟、iOS IPA与Android AAB签名构建；记录digest/架构/版本/退出码与阻塞项，旧业务及注册未全部验收不得宣称完成

**Checkpoint**: 该阶段的实现与适用验收通过后再推进依赖阶段；缺少工具、设备或凭据明确记录，不能勾选未执行的验收。

## Dependencies & Execution Order

```text
Phase1工具/基线 → Phase2 Go迁移/共同校验/Auth隔离/Docker
                                   ↓
                          US1注册与确认（P1）
                                   ↓
                          US2交互校验（P1）
                                   ↓
                          US3故障恢复（P2）
                                   ↓
                       Phase6完整交付证据与回归
```

### Phase Dependencies

Phase2阻塞所有用户故事；必须先完成既有路由迁移和受控Auth路径，不能因旧Dart能启动就跳过Go前置。迁移过程中Dart源码仅作为对照，不同时启用两个正式后端。数据库迁移只增量执行，不以db-reset解决真实用户资料。

### User Story Dependencies

US1使用共同validator及基本幂等，不依赖US2才能拒绝无效输入，也不等待US3才保护已有凭据。US2依赖US1页面/匿名API以校验UI和绕过页面场景，但共同数据集和两端validator已在Phase2就绪。US3依赖US1intent/receipt和US2字段状态；它扩展故障覆盖，不能把唯一性和无密码覆盖从US1延迟。完整生产发布需要全部故事及交付门禁。

### Within Each User Story

测试预期→模型/迁移→仓库/服务→路由→客户端→界面→集成验收。T019前置提供发码核心及独立限流，T026仅绑定路由；T022数据库用户名约束放宽后T025才能写入新资料。测试定义任务可用fake断言完成，真实集成结果必须在故事末单独运行；不得让先写测试任务因后续实现未完成而阻断实现。所有模型约束以data-model.md及validation.md为准。

### Parallel Opportunities

Setup配置秘密边界和共同数据集可在工程骨架后并行；Phase2两个语言validator可在共同样例后并行编写，均不写对方文件。US1契约测试定义可与注册模型/迁移准备并行；US2客户端/服务端校验场景分别独立；US3恢复场景定义与实现准备可独立。跨阶段并行不默认允许。

## Parallel Example: User Story 1

`apps/api/test/integration/registration_happy_path_test.go` 与 `supabase/migrations/202611100001_registration.sql` 可分别准备；服务等待迁移和repository，真实Auth测试在本故事末运行，不能提前标通过。

## Parallel Example: User Story 2

`apps/mobile/test/screens/register_validation_test.dart` 和 `apps/api/test/integration/registration_validation_test.go` 可同时定义，均读取已有validation-cases.json；错误码与UI入口修改串行整合。

## Parallel Example: User Story 3

`apps/api/test/integration/registration_recovery_test.go` 可在相同阶段与recovery服务准备并行；后续限流、响应策略和UI触碰共同服务时按序执行。安全/性能/视觉最终证据任务可并行采集，但须在功能稳定后。

## Implementation Strategy

### MVP First (User Story 1 Only)

完成Phase1/2及US1，演示四字段有效输入→确认邮件→同身份用户名→bootstrap进入；共同规则已完整生效、基本重复邮箱不覆盖。此为受控环境MVP，不以跳过US3故障及生产私网迁移门禁宣称可上线。

### Incremental Delivery

US2完善所有交互校验与可访问性；US3补齐崩溃/超时/并发恢复与限流；最终阶段完成现有照片回归、Go/Docker及两平台发布验证。实施仅创建/修改可审阅代码与本地测试，不自动进行生产迁移或部署。

## Requirement Coverage

| 需求 | 工作范围 |
| --- | --- |
| FR-001/005 | US1注册入口与双密码可见性 |
| FR-002/003/004 | Phase1共同样例、Phase2双validator、US2字段反馈与绕过客户端测试 |
| FR-006/007/008 | US1身份/资料/确认门禁、US3崩溃恢复 |
| FR-009/010 | Phase2受控Auth网关、US1Admin创建与通用提示、US3旧账户回归 |
| FR-011/012 | US1基本幂等、US3并发/超时/资料与邮件恢复 |
| FR-013/014/015 | 各故事生命周期与辅助功能测试、最终秘密检查/双端截图与构建 |
| SC-001/003/005 | 最终性能与可用性量测 |
| SC-002 | 共同样例、US2客户端及服务端全边界验证 |
| SC-004/006 | US3并发/旧凭据不变，最终安全/两端无秘密持久化证据 |

## Notes

- 共享本功能上下文，不修改001任务的完成标记，也不沿用其中Dart后端实现方向。
- 合成fixture密码不是用户秘密；任何日志/截图不得包含真实密码、确认密码、OTP、receipt或管理员key。
- 所有Go依赖、Auth镜像摘要、邮件配置与原始Auth源站不可绕过都需真实验证；技术不满足时报告阻塞，不能通过放宽密码策略或恢复公开signup绕过。

## Implementation Status (2026-11-12)

45 of 51 tasks are checked because they were executed and observed in this
workspace. The six that remain open are listed here with the concrete reason,
so nothing is implied as shipped.

| Task | State | Reason / deviation |
| --- | --- | --- |
| T030 | blocked | Client suites all run headless and pass (`test/auth/registration_happy_path_test.dart`, 6 tests). `integration_test/registration_test.dart` is written and analyses cleanly, but the iOS and Android stages need a simulator, emulator or physical device and `flutter devices` lists none here. |
| T036 | blocked | The shared Unicode/Emoji samples, both validators, the widget behaviour and the 200% render are verified. On-device keyboard, screen-reader and real-font checks in `integration_test/registration_validation_test.dart` are written but cannot run without a device. |
| T044 | blocked | Backend recovery is proven against the real stack (lease, lost profile write, nonce mismatch, concurrent claim, key semantics, resend, limits). The device half in `integration_test/registration_recovery_test.dart` needs a device. |
| T048 | partial | SC-003 measured (p95 < 5 ms local validation) and SC-005 measured (n=8, p95 = 164.2 ms). SC-001, "90% of first-time users finish within two minutes", needs real participants on hardware and is not measured; the device performance test is written but not run. |
| T049 | partial | Five golden renders cover the form (pristine/errors/filled), the confirmation screen and 200% text scale, and two real layout defects were fixed from them. iOS/Android device screenshots and the VoiceOver/TalkBack walkthrough are not produced: no device is attached. |
| T051 | blocked | Quickstart and README commands were executed (bootstrap, migrate, dev-api, container build/smoke, all test gates) and the image digest is recorded. iOS IPA and Android AAB release builds need signing identities and provisioning profiles/keystore that this environment does not have. |

All other tasks were executed; the evidence for each lives in
`validation/{registration,validation,recovery,security,performance,visual,migration,builds}.md`.
