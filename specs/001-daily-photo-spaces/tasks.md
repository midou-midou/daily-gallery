# Tasks: 每周照片时间线与沉浸式地图空间

**Input**: `specs/001-daily-photo-spaces/` 下的 spec.md、plan.md、research.md、data-model.md、contracts/、quickstart.md。
**Prerequisites**: 已完成方案设计；执行时同时遵循 `.specify/memory/constitution.md` v1.3.0。
**Tests**: 规格的独立验收/SC及宪章明确要求风险验证，故包含对应自动/真机测试任务；不要求额外测试驱动流程。契约测试先定义预期，故事结束必须运行通过。
**Organization**: 共4个用户故事，按P1时间线→P1分享→P1地图→P2邀请组织；共同身份/存储前置在Phase2，浏览故事通过种子独立验证。

## Format: `[ID] [P?] [Story] Description`

每项均为未完成任务；`[P]`仅表示同一阶段、共同前置已完成时文件独立可并行，不表示可跨过前置阶段。路径均相对于仓库根目录。所有未标并行的任务按序执行；注册路由、修改公共导出与入口文件由当前任务负责人串行整合。

## Path Conventions

`apps/mobile/`为Flutter双平台，`apps/api/`为Dart服务，`packages/`为公共包，`supabase/`为数据库/本地服务；运行证据位于本功能 `validation/`。

**实现状态（2026-10-29）**：源码已创建；静态分析、单元/组件测试、API 编译与 `/v1/health` 冒烟通过。迁移、种子、本地 Supabase、真实设备、真机分享/地图/邀请与签名构建受环境限制未验证，详见 `validation/builds.md`。本文件的复选框仅代表任务是否真实完成，未验证项保持未勾选。

## Phase 1: Setup（共享工程基础）

**Goal**: 建立可复现的 pnpm/Pub monorepo 和 Makefile。此阶段不实现业务。

**Independent Test**: 根目录工具检查与指定包命令可执行，缺少平台工具明确失败。

- [x] T001 固定 Flutter 3.47.0、随附 Dart、Node 24 和 pnpm 11.3.0，建立工具检测与无秘密配置示例，在 `.flutter-version`、`.node-version`、`package.json`、`scripts/check-tools.mjs`、`.env.example`、`.gitignore` 记录版本、客户端/服务端配置边界及原图不得清理规则；实施前先安装并验证缺失工具（当前主机 Node 22.22.3 低于基线、PATH 无 Flutter/Dart），版本不符时 `make bootstrap` 立即失败并打印所需版本；Volta 以 `package.json` 的 `volta.node`/`volta.pnpm` 字段固定，`.node-version` 供 fnm/asdf；Flutter 3.47.0 无法获取时记录阻塞，不得静默改用 latest
- [x] T002 初始化 `apps/mobile/pubspec.yaml`、`apps/api/pubspec.yaml`、`packages/domain/pubspec.yaml`、`packages/api_client/pubspec.yaml`、`packages/design_system/pubspec.yaml` 及根 `pubspec.yaml`；建立 mobile→domain/api_client/design_system、api→domain、api_client→domain 的无环 Pub workspace；`packages/api_client` 保持纯 Dart，不依赖 Flutter 或平台插件
- [x] T003 配置 `pnpm-workspace.yaml` 和各 `apps/*/package.json`、`packages/*/package.json` 包装脚本，通过 `scripts/workspace.mjs` 显式按 Dart 依赖图排序；纯源码包检查而不伪造编译产物
- [x] T004 解析并提交 `pnpm-lock.yaml`、`pubspec.lock`，在 `README.md` 区分首次生成锁文件与后续 frozen 安装，保证 bootstrap 检测锁漂移且不使用浮动 latest
- [x] T005 实现根 `Makefile` 与根 `package.json` 的 help/bootstrap/format-check/analyze/test/build/build-ios/build-android/clean/run-ios/run-android/dev-api/fixtures 入口；dev-api 用本地 ENV 启动 apps/api，fixtures 委派 `scripts/fixtures.mjs` 且拒绝非 local 环境；按 PACKAGE 选择包，失败传播，聚合构建缺任一平台必须失败，clean 仅删声明生成物
- [x] T006 [P] 配置根 `analysis_options.yaml`、`apps/api/analysis_options.yaml` 与 `apps/mobile/analysis_options.yaml`，按 Dart/Flutter 单元调用对应格式、分析、测试工具
- [ ] T007 [P] 初始化 `supabase/config.toml` 和 `scripts/services.mjs`，提供 Makefile 的 services-up/services-down/db-reset ENV=local 入口（dev-api/fixtures 由 T005 定义）；仅显式本地重置，默认停止不删数据
- [x] T008 [P] 配置 `apps/mobile/ios/Podfile`、`apps/mobile/ios/Runner/Info.plist`、`apps/mobile/android/app/build.gradle.kts`、`apps/mobile/android/app/src/main/AndroidManifest.xml`，设 iOS15+/Android24+，建立相册/照片位置权限说明，不申请设备实时定位
- [ ] T009 在 `apps/api/Dockerfile`、`scripts/build.mjs` 和 `README.md` 实现 Dart API 编译及 iOS release IPA/Android release AAB 构建，列明签名输入与产物路径；模拟器构建不能冒充发布构建

**Checkpoint**: 本阶段任务及独立验证完成后再进入依赖它的阶段；未具备设备/凭据的检查必须记录阻塞。

## Phase 2: Foundational（故事共同前置）

**Goal**: 提供所有故事需要的模型、身份、成员读取、媒体与客户端接口基础。全部完成后开始故事阶段。

**Independent Test**: 本地两个已登录夹具用户可访问自己的测试空间；无权限请求拒绝，公共依赖与假时钟可注入。

- [ ] T010 在 `packages/domain/lib/src/models.dart` 定义 User、Space、Membership、MemberShareState、Photo、ShareAttempt、Invitation DTO，所有标识 UUID、时间 UTC；保留数据模型的 `role(owner/member)`、`status(active/left)`、`mode(manual/automatic)` 和 `auto_location=false` 默认值
- [ ] T011 在 `packages/domain/lib/src/policies.dart` 与 `packages/domain/test/policies_test.dart` 实现并验证连续24h资格、168h过期和坐标规则：`Photo.lat 范围 [-90,90]，lng [-180,180]`、`source 为 capture/manual，缺位置时三字段均为空`；客户端时间不能控制服务端发布；在 `packages/domain/lib/src/source_digest.dart`、`packages/domain/test/source_digest_test.dart` 定义source-sha256-v1的流式SHA-256、64位小写十六进制编码与固定测试向量，不依赖Flutter或设备asset ID
- [ ] T012 在 `supabase/migrations/202610290001_core.sql` 建立 User/Space/Membership/MemberShareState 基础表；Space `name(1–80)`，Membership `复合主键；退出后保留原行，可幂等重新加入`；share state `复合主键，长期保留，退出不删；首次默认 manual，无自动上传`；默认拒绝移动端直接表访问
- [ ] T013 在 `supabase/seed.sql`、`apps/api/test/support/fixtures.dart` 和 `scripts/fixtures.mjs` 仅建立隔离的两账户/空间/成员基础夹具；本阶段种子不得引用尚未建立的Photo或ShareAttempt表，照片到期夹具移至T021；测试身份经本地Auth建立，不添加生产改时或绕权端点；`scripts/fixtures.mjs` 接入 `make fixtures`
- [ ] T014 在 `apps/api/bin/server.dart`、`apps/api/lib/src/config.dart`、`apps/api/lib/src/http/router.dart` 实现 Shelf 服务、GET /v1/health、统一 server_now/request_id/错误、连接池和秘密脱敏，缺配置启动失败
- [ ] T015 [P] 在 `apps/api/lib/src/auth/auth_middleware.dart`、`apps/api/lib/src/auth/membership_guard.dart` 实现签名/issuer/audience/expiry校验、JWKS刷新及本地Auth兼容校验；每请求验证active membership，非成员统一404，不仅解码JWT
- [ ] T016 [P] 在 `apps/api/lib/src/storage/private_media_storage.dart`、`supabase/migrations/202610290002_storage.sql` 设置私有桶与服务端专用访问，封装对象写读删，禁止客户端直读与生成签名读取URL；注入存储失败与时钟接口
- [ ] T017 [P] 在 `packages/api_client/lib/src/client.dart` 定义 TokenStore 端口并实现Auth令牌注入、DTO/错误解码、request_id/server_now处理、取消旧请求和成员失效通知；令牌读写经该端口注入，api_client 不引入 Flutter 或平台插件，安全存储实现在 apps/mobile（T019）
- [ ] T018 [P] 在 `packages/design_system/lib/src/tokens.dart`、`packages/design_system/lib/src/components.dart` 实现共享浅色/近黑/黄色token、大圆角照片容器、胶囊按钮及圆形浮控件，触控至少48逻辑像素，字体放大及语义标签可用
- [ ] T019 在 `apps/mobile/lib/auth/auth_controller.dart`、`apps/mobile/lib/auth/login_page.dart`、`apps/mobile/lib/app.dart` 实现邮箱OTP、会话恢复/安全保存、登录壳和测试空间注入；通过已有Auth获取身份，不自行维护密码；加入/创建真实入口留给US4；在 `apps/mobile/lib/auth/secure_token_store.dart` 用 flutter_secure_storage 实现 T017 的 TokenStore 端口并注入

**Checkpoint**: 本阶段任务及独立验证完成后再进入依赖它的阶段；未具备设备/凭据的检查必须记录阻塞。

## Phase 3: User Story 1 — 一周时间线 (Priority: P1) 🎯 浏览MVP

**Goal**: 浏览自己与其他成员滚动七天照片，支持作者、时间、大图及到期清除。

**Independent Test**: 用本地已登录成员及两位作者的种子照片独立验证：倒序、前日保留、168h拒读、空状态、分页、大图；无需先完成上传或邀请UI。

- [ ] T020 [P] [US1] 在 `apps/api/test/integration/timeline_contract_test.dart` 定义真实DB/私有桶契约测试，覆盖两作者排序、稳定分页、前日保留、168h前后、非成员原媒体路径拒读及存储故障；使用注入时钟不用sleep等待
- [ ] T021 [US1] 在 `supabase/migrations/202610290003_photos.sql` 建立 Photo 与 DeletionJob，`expires_at=published_at+168h；坐标成对为空或有效`，索引 `Photo(space_id,published_at DESC,id DESC)` 和 expires_at；删除作业由发布事务预建（eligible_at=expires_at），photo_id 外键 ON DELETE SET NULL，无媒体内容、成功前持续保留；在 `supabase/seeds/photos.sql`、`scripts/fixtures.mjs` 添加照片到期夹具（夹具同时写入对应 DeletionJob），仅在本迁移之后执行，不依赖US2的ShareAttempt表
- [ ] T022 [US1] 在 `apps/api/lib/src/photos/photo_repository.dart` 实现当前空间有效照片读取和签名游标，列表 `limit(1–100,默认30)`，按发布时间/id倒序；过期判定 `now<expires_at` 不依赖worker状态
- [ ] T023 [US1] 在 `apps/api/lib/src/photos/photo_routes.dart` 实现 GET photos/list/detail/media；字节经鉴权网关返回 `Cache-Control: private, no-store`，无302直链，不泄露storage key、源ID、GPS元数据或其他空间信息
- [ ] T024 [US1] 在 `apps/api/lib/src/workers/deletion_worker.dart`、`apps/api/test/integration/deletion_worker_test.dart` 实现每分钟领取 `eligible_at<=now` 的 DeletionJob、SKIP LOCKED认领、幂等重试和孤儿对象删除；对象删除成功后移除对应 Photo 行并标记作业完成；验证worker失败仍即时拒读、正常一分钟内清理及最老积压超5分钟告警
- [ ] T025 [US1] 在 `packages/api_client/lib/src/photos_api.dart` 实现列表/详情/媒体客户端，传递游标、认证与取消信号，拒绝把受保护媒体缓存为永久可读URL
- [ ] T026 [US1] 在 `apps/mobile/lib/photos/photo_store.dart` 实现按空间隔离的共享itemsById/分页、server_now+单调时钟锚、到期裁剪、请求代次；退出清空，离线冷启动不展示，恢复先校身份与时间；管理本地媒体临时文件与缩略图缓存的生命周期，到期、退出空间和下次冷启动时清除，清理失败下次重试且不因清理失败继续展示
- [ ] T027 [US1] 在 `apps/mobile/lib/timeline/timeline_page.dart`、`apps/mobile/lib/photos/photo_detail_sheet.dart` 实现倒序日期分组、作者/发布时间、完整大图、翻页、刷新、empty/loading/retryable_error及固定按钮避让
- [ ] T028 [US1] 在 `apps/mobile/test/timeline/timeline_test.dart`、`apps/mobile/integration_test/timeline_test.dart` 验证前日与新日并存、本人未分享可看他人、改设备时间不能延长、详情停留到期关闭及底部最后项可见；验证到期或退出后本地临时媒体文件被清除；运行本故事API和客户端测试

**Checkpoint**: 本阶段任务及独立验证完成后再进入依赖它的阶段；未具备设备/凭据的检查必须记录阻塞。

## Phase 4: User Story 2 — 每人每日随机或自选分享 (Priority: P1)

**Goal**: 每位成员每空间24h最多一张，独立配置多相簿自动或手动，后台受限恢复仅一次。

**Independent Test**: 两位夹具成员分别随机/手动发布；跨设备并发、切模式、撤权与离线恢复均不能绕过名额；退出重加的完整端到端验收延后至US4；手动未选图零代发。

- [ ] T029 [P] [US2] 在 `apps/api/test/integration/publish_contract_test.dart` 编写begin/content/complete真实事务测试，覆盖幂等键、两会话并发仅一成功、24h边界、不同成员/空间独立、暂停/revision变动和持久state的24h名额不重置；真实退出→重新加入的端到端测试由T054/T061在US4执行
- [ ] T030 [US2] 在 `supabase/migrations/202610290004_attempts.sql` 建立ShareAttempt和state约束，`unique(user_id,space_id,idempotency_key)`、`临时对象最多保留 1h`、`result_photo_id 外键 ON DELETE SET NULL`，last_published_at与fingerprint不可因模式变化清空；按data-model.md新增last_content_digest与attempt.source_content_digest，摘要须为SHA-256的64位小写十六进制字符串
- [ ] T031 [US2] 在 `apps/api/lib/src/sharing/settings_repository.dart`、`apps/api/lib/src/sharing/settings_routes.dart` 实现GET/PATCH本人设置，expected_revision乐观检查，sources_changed仅递增revision不上传相簿ID；退出/暂停与完成统一按share-state→membership锁顺序
- [ ] T032 [US2] 在 `apps/api/lib/src/sharing/attempt_repository.dart`、`apps/api/lib/src/sharing/attempt_routes.dart` 实现begin/cancel与24h预检，幂等返回原attempt，begin不预占名额，1h过期410、已发布取消409
- [ ] T033 [P] [US2] 在 `apps/api/lib/src/media/image_normalizer.dart` 实现内容解码/校验与全新像素重编码，`默认媒体上限 20 MiB、解码上限 50MP`、仅JPEG/PNG，移除EXIF/XMP/IPTC/GPS并生成无元数据缩略图；在隔离任务中处理，超限413或422
- [ ] T034 [US2] 在 `apps/api/lib/src/sharing/upload_service.dart` 实现content上传校验checksum、规范化后存私有临时对象；失败/崩溃对象进入清理流程，未complete前不可被成员读取
- [ ] T035 [US2] 在 `apps/api/lib/src/sharing/publish_service.dart` 实现complete事务锁、active/revision/mode/paused/24h校验，服务端写published_at与168h到期，成功才消耗名额；幂等返回原Photo；仅自动上传且auto_location=false时拒绝附位置，手动确认的显式位置不受该开关限制；成功事务同步last_content_digest并写入 DeletionJob(eligible_at=expires_at)，失败不改摘要
- [ ] T036 [US2] 在 `packages/api_client/lib/src/sharing_api.dart` 实现设置、begin/content/complete/cancel，保留稳定幂等键和原result，NEXT_SHARE_NOT_READY展示next_share_at，区分可重试故障与永久冲突；GET本人sharing读取last_content_digest，begin提交source_content_digest，不在空间Photo DTO中暴露摘要
- [ ] T037 [US2] 在 `apps/mobile/lib/media/local_media_repository.dart` 实现photo_manager多相簿分页、limited/撤权/云资产不可读、唯一asset候选等概率抽样，排除上次图；单候选允许重复；使用 `packages/domain/lib/src/source_digest.dart` 定义的source-sha256-v1流式计算原始资源文件SHA-256，与本人sharing.last_content_digest比较以跨设备排除相同原文件，重新从剩余候选等概率抽取；摘要不可得的资源视为不可用并提示，绝不删原图
- [ ] T038 [US2] 在 `apps/mobile/lib/media/device_source_store.dart`、`apps/mobile/lib/media/media_exporter.dart` 保存本地DeviceSourceSetting的 `user_id, space_id, device_id, album_ids[], permission_state, local_revision`，相簿ID不上传；HEIC导出JPEG、去GPS、来源/权限变化取消旧尝试并同步revision
- [ ] T039 [US2] 在 `apps/mobile/lib/sharing/share_controller.dart` 实现manual_waiting/not_due/selecting/uploading/complete/failed/waiting_conditions/paused状态及发布前权限复检；独立模式、暂停恢复均不重置名额，手动来源不局限自动相簿
- [ ] T040 [US2] 在 `apps/mobile/lib/sharing/share_settings_sheet.dart`、`apps/mobile/lib/sharing/photo_picker_page.dart`、`apps/mobile/lib/sharing/publish_preview_sheet.dart` 实现双开关默认关闭、七天/可见人群确认、多相簿选择、手动单图预览确认/取消、失败恢复及下次分享状态；位置预览基础由US3补齐
- [ ] T041 [US2] 在 `apps/mobile/lib/background/share_scheduler.dart`、`apps/mobile/ios/Runner/AppDelegate.swift`、`apps/mobile/android/app/src/main/AndroidManifest.xml` 接入workmanager及前台/网络恢复同一串行调度器，受限不预传不多轮补发，退出/撤权/暂停取消，手动不触发
- [ ] T042 [US2] 在 `apps/mobile/test/sharing/share_controller_test.dart`、`apps/mobile/test/media/random_selection_test.dart`、`apps/api/test/integration/media_privacy_test.dart` 验证随机去重/均匀算法、权限变动、取消/重试、自动元数据零泄漏；验证auto_location=false时手动带位置成功而自动带位置被拒、相同原文件跨设备摘要一致、失败不覆盖历史摘要及摘要不向其他成员泄露；运行发布并发测试并保存结果
- [ ] T043 [US2] 在 `apps/mobile/integration_test/sharing_test.dart`、`specs/001-daily-photo-spaces/validation/sharing.md` 分别记录iOS/Android相册部分授权、HEIC、后台限制恢复、手动等待、多成员各一张与原图不变；退出/重加场景留至T061，本阶段不依赖US4端点的真机结果，缺设备/凭据记阻塞

**Checkpoint**: 本阶段任务及独立验证完成后再进入依赖它的阶段；未具备设备/凭据的检查必须记录阻塞。

## Phase 5: User Story 3 — 沉浸式地图与照片位置 (Priority: P1)

**Goal**: 全屏地图展示同空间一周内带位置照片，支持同点多图及本人补点/移除。

**Independent Test**: 有位置、无位置、同坐标、跨日期变更线和到期样本中，地图集合等于有效照片有位置子集；修改位置不改名额或保留期。

- [ ] T044 [P] [US3] 在 `apps/api/test/integration/map_location_contract_test.dart` 定义bbox稳定翻页、跨空间隔离、168h边界、本人位置修改/移除和version冲突契约，验证无位置与过期不出现，使用超过100条分页样本
- [ ] T045 [US3] 在 `apps/api/lib/src/photos/map_routes.dart`、`apps/api/lib/src/photos/location_service.dart` 实现map-photos与位置PATCH，bbox绑定游标、limit≤100，仅本人未过期Photo可改；`source 为 capture/manual，缺位置时三字段均为空`、expected_version冲突409，不改发布时间/到期/名额
- [ ] T046 [US3] 在 `packages/api_client/lib/src/map_api.dart` 实现视口分页与位置写入，跨日期变更线拆两bbox且按id去重，直到所有页加载完才声明完整；旧视口取消请求
- [ ] T047 [US3] 在 `apps/mobile/lib/map/map_controller.dart` 实现与PhotoStore共享id/expiry/version、当前视口分页、聚合/选中/详情状态；不以时间线第一页作为完整地图来源
- [ ] T048 [US3] 在 `apps/mobile/lib/map/map_page.dart`、`apps/mobile/lib/map/photo_marker.dart` 实现flutter_map浅色全屏瓦片、白色圆形控件、黄色描边缩略图、聚合徽标、同坐标列表与圆角详情，保留署名及地图手势上下文
- [ ] T049 [P] [US3] 在 `apps/mobile/lib/map/location_picker_sheet.dart`、`apps/mobile/lib/media/photo_location_reader.dart` 接入拍摄位置、无GPS/无授权降级和手动选点/跳过；仅请求照片GPS读取权限，不请求当前位置，取消选点仍可无位置发布
- [ ] T050 [US3] 在 `apps/mobile/lib/sharing/publish_preview_sheet.dart`、`apps/mobile/lib/photos/photo_detail_sheet.dart` 集成手动发布位置显示/移除、本人已发照片补点/修改/移除，auto_location开关只作用后续自动发布；状态更新同步两页且媒体依然无GPS
- [ ] T051 [US3] 在 `apps/mobile/lib/navigation/space_shell.dart`、`apps/mobile/lib/map/map_config.dart` 接入仅Timeline/Map两个主入口和保持当前空间，配置MapTiler URL/key/attribution；tile_error/no_located_photos支持重试或切时间线，不增加骑行/扫码/实时定位功能
- [ ] T052 [US3] 在 `apps/mobile/test/map/map_state_test.dart`、`apps/mobile/integration_test/map_test.dart` 验证同点多图可逐张打开、位置移除同步、地图断网回退、停留到期关闭与跨页集合一致，运行API契约测试
- [ ] T053 [US3] 在 `specs/001-daily-photo-spaces/validation/map.md`、`specs/001-daily-photo-spaces/validation/screenshots/map/` 记录两平台水域/道路背景、选中/聚合/详情及中文放大截图，核查地图全屏、底部间距和定位权限未申请

**Checkpoint**: 本阶段任务及独立验证完成后再进入依赖它的阶段；未具备设备/凭据的检查必须记录阻塞。

## Phase 6: User Story 4 — 创建空间与邀请成员 (Priority: P2)

**Goal**: 真实用户创建空间、通过链接或码加入，退出即时撤权并保留历史名额。

**Independent Test**: A创建，B分别用链接/码加入；重置旧邀请拒绝，退出后旧媒体地址拒读，A继续查看B未到期分享。

- [ ] T054 [P] [US4] 在 `apps/api/test/integration/space_invite_contract_test.dart` 定义创建/邀请获取重置/重复加入/退出测试，覆盖reset与join并发顺序、普通成员越权、旧两形式失效、创建者退出返回OWNER_CANNOT_LEAVE且无状态变动、以及真实退出重加名额不变
- [ ] T055 [US4] 在 `supabase/migrations/202610290005_invitations.sql` 建立Invitation，`一个有效 generation；token 至少128位随机，code 10位无歧义大写字符；加密原值仅 owner 可取`，code_hash唯一；原值用服务端密钥加密，不写日志
- [ ] T056 [US4] 在 `apps/api/lib/src/spaces/space_service.dart`、`apps/api/lib/src/spaces/space_routes.dart` 实现空间列表/创建/members及本人退出；`name(1–80)`，创建同时建立owner active membership，owner退出返回OWNER_CANNOT_LEAVE；退出保留share state和有效历史
- [ ] T057 [US4] 在 `apps/api/lib/src/invites/invite_service.dart`、`apps/api/lib/src/invites/invite_routes.dart` 实现owner取码/重置与用户加入，重置/加入锁同邀请行；token/code二选一、码去空格转大写、重复加入幂等，账户+IP每分钟5次失败后429带retry_after
- [ ] T058 [US4] 在 `packages/api_client/lib/src/spaces_api.dart`、`apps/mobile/lib/spaces/space_picker_page.dart`、`apps/mobile/lib/spaces/members_sheet.dart` 实现真实空间选择/创建/成员/退出，接入Shell；退出先取消本人任务与清空媒体，已有他人照片正常保留
- [ ] T059 [US4] 在 `apps/mobile/lib/invites/invite_sheet.dart`、`apps/mobile/lib/invites/join_page.dart` 实现复制当前邀请、重置、输入邀请码、链接登录后确认加入，默认manual且自动/位置未开启；错误邀请不泄露成员或照片
- [ ] T060 [US4] 在 `apps/api/lib/src/http/invite_landing.dart`、`apps/mobile/ios/Runner/Runner.entitlements`、`apps/mobile/android/app/src/main/AndroidManifest.xml`、`apps/api/lib/src/http/app_links.dart` 实现HTTPS邀请落地及Apple/Android域名关联文件，已安装进确认、未安装引导并提供可复制码；不以scheme直接授予成员身份
- [ ] T061 [US4] 在 `apps/mobile/integration_test/invites_test.dart`、`specs/001-daily-photo-spaces/validation/invites.md` 运行真实两账户链接/码加入、登录中断恢复、退出后旧媒体拒读、已分享继续保留至七天、重加名额与摘要保留、创建者不能退出的明确提示，记录两端结果

**Checkpoint**: 本阶段任务及独立验证完成后再进入依赖它的阶段；未具备设备/凭据的检查必须记录阻塞。

## Phase 7: Polish & Cross-Cutting Concerns

**Goal**: 完成所有故事的质量、性能、视觉、构建和运行交付证据。

**Independent Test**: 宪章与SC-001–009均有记录；缺少真机、签名或服务配置时如实阻塞，不宣称交付完成。

- [ ] T062 在 `scripts/test-integration.mjs`、`scripts/test-e2e.mjs`、`Makefile` 接入所有真实DB/Storage与指定平台测试，建立临时隔离数据和异步资源清理；公共包变更同时覆盖消费应用
- [ ] T063 [P] 在 `scripts/verify-workspace.mjs`、`scripts/test-build.mjs` 验证无环依赖、正确cwd、指定包作用范围、拓扑顺序、命令失败传播、frozen锁漂移、run-ios/run-android委派与clean边界；使用受控命令桩验证失败，不运行破坏性清理
- [ ] T064 [P] 在 `.github/workflows/ci.yml`、`.github/workflows/release-check.yml` 配置Linux API与macOS/Android平台作业，仅复用Makefile入口；未配置凭据必须显式失败或标记未发布，不以跳过宣称双平台构建完成
- [ ] T065 [P] 在 `apps/mobile/integration_test/performance_test.dart`、`specs/001-daily-photo-spaces/validation/performance.md` 测量100张两页p95≤3s、≤10MB发布p95≤60s、看地图照片≤3次操作；记录网络/设备/样本数，按SC-001/009记录3分钟首次流程90%和1分钟邀请95%完成率
- [ ] T066 [P] 在 `specs/001-daily-photo-spaces/validation/security.md` 汇总JWT、非成员、退出撤权、签名直链不可用、GPS字节检查、API/地图故障、清理失败重试与物理删除延迟证据，逐项对应SC-003–008，检查生产无测试改时入口及客户端无服务秘密
- [ ] T067 [P] 在 `specs/001-daily-photo-spaces/validation/visual.md`、`specs/001-daily-photo-spaces/validation/screenshots/timeline/` 记录两平台时间线/选图/空错状态/大图截图，复核照片主体、大圆角、黑白按钮、地图白色浮控件/黄色点位、字体放大、安全区与遮挡
- [ ] T068 在 `README.md`、`specs/001-daily-photo-spaces/quickstart.md` 补全实际安装、命令、环境与产物路径，运行完整quickstart；在 `specs/001-daily-photo-spaces/validation/builds.md` 记录Make格式/分析/测试、API可执行文件、签名IPA/AAB的版本与退出码及尚缺条件
- [ ] T069 在 `specs/001-daily-photo-spaces/validation/release-readiness.md` 核对生产邮件/Supabase配置、HTTPS邀请域名、MapTiler许可/地区网络/署名、删除告警与双平台签名，整理SC-001–009及宪章I–VII证据链接，不执行部署或提交商店

**Checkpoint**: 本阶段任务及独立验证完成后再进入依赖它的阶段；未具备设备/凭据的检查必须记录阻塞。

## Dependencies & Execution Order

### Phase Dependencies

```text
Setup → Foundational → US1时间线 → US2每日分享 → US3地图 → US4空间邀请 → Polish
                          │           │           │          │
                      种子独立验收  双成员独立验收  位置夹具验收  真实加入退出验收
```

以上是无冲突的推荐交付顺序。US1不依赖US2上传与US4邀请UI，使用本地Auth成员/照片种子可独立交付浏览演示；US2依赖US1媒体/PhotoStore与照片表；US3依赖US1共用照片/到期能力及US2位置预览入口。US4需US2协调器用于退出取消，完整验证也需US1媒体网关；因此US2仅验证持久名额状态，真实退出重加验收在US4的T054/T061完成。基础种子T013仅使用core表，照片种子在T021迁移后生成。不得将全部故事声称为互不依赖。

### Within Each User Story

测试任务定义验收 → 所需迁移/模型 → 数据仓库与服务 → API →客户端 → UI整合 → 故事验收。测试可以在实现前写出，但只有运行并通过才可勾选任务；同一任务含真机记录时不能以单元测试代替。

### Parallel Opportunities

Setup的静态分析/本地服务/平台配置在工作区建立后可以并行；Foundational的鉴权、存储、API客户端和设计系统在基础模型及服务入口就绪后文件独立。各故事仅明确标[P]的任务可在相同阶段前置完成后并行。跨故事若改相同DTO、PhotoStore、路由注册、清单或预览文件，必须串行整合。

## Parallel Example: User Story 1

契约测试设计可与本故事实现的第一项迁移并行准备，测试使用Phase2夹具；媒体服务、客户端和UI仍按依赖串行。示例：`apps/api/test/integration/timeline_contract_test.dart` 与 `supabase/migrations/202610290003_photos.sql` 分别编辑，不同时修改路由入口。

## Parallel Example: User Story 2

共享Photo与state基础就绪后，`apps/api/test/integration/publish_contract_test.dart` 和 `apps/api/lib/src/media/image_normalizer.dart` 可独立编写；上传服务必须等待规范化器，complete等待attempt与设置仓库，禁止提前进行发布整合。

## Parallel Example: User Story 3

明确地图API契约后，`apps/api/test/integration/map_location_contract_test.dart` 与 `apps/mobile/lib/map/location_picker_sheet.dart` 可并行；地图state依赖API客户端，预览整合等待手选位置组件。

## Parallel Example: User Story 4

`apps/api/test/integration/space_invite_contract_test.dart` 可与邀请迁移并行准备；重置/加入服务完成后再整合移动端，域名关联与Android清单修改须避开后台配置任务。

## Implementation Strategy

### MVP First (User Story 1 Only)

完成Setup与Foundational，再完成US1，用已登录成员和七天样本演示真实服务端读取、时间线和过期拒读。这是浏览MVP，不宣称具备每日投稿、地图或邀请。可对该切片验收后继续执行，不需要在检查点停止整个已授权实现。

### Incremental Delivery

US2补齐用户真实分享，形成“相簿→发布→一周时间线”闭环；US3增加第二主页面与位置编辑；US4用真实建空间/邀请替换夹具入口。最终阶段补全两端性能、视觉、发布构建和生产前置证据。

### Parallel Team Strategy

如实施时允许多人协作，只并行本文件标[P]且阶段前置已满足的独立文件任务；共享入口由单一负责人整合。任务列表不自行授权创建新聊天、发布、部署或商店提交。

## Requirement Coverage

| 需求 | 阶段/故事 |
| --- | --- |
| FR-001、019、020 | Phase2身份与成员守卫、US4空间/邀请/退出、US1鉴权媒体 |
| FR-002、003、012 | US1时间线/168h清理/媒体、US3双页壳与地图到期 |
| FR-004–011、013、022 | US2设置/相簿/事务名额/调度/重试/状态及原图保护 |
| FR-014–018 | US3地图/聚合/位置管理；US2双开关及GPS规范化 |
| FR-021、023 | 各故事异常状态与真机验收、Phase7性能/视觉/构建 |
| SC-001–009 | 各故事独立验收、Phase7性能/安全/发布证据 |

## Notes

- 任务开始时先读引用设计文件；发现契约冲突应记录并修正，不静默改变24h/168h语义。
- 当前Flutter/Dart未在PATH发现，主机Node为22.22.3、低于Node24基线；先完成环境任务，不编造构建、提交或测试成功。
- 生产账户、地图网络许可、邮件、邀请域名与签名缺失不会阻止编写可验证实现，但相关验收不能标完成。
- 源图、照片缓存、共享媒体和后台任务必须遵守不同生命周期；无永久照片离线库、无未确认功能扩展。
