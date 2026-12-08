# Tasks: 我的页面

**输入**：[规格](spec.md)、[计划](plan.md)、[研究记录](research.md)、[数据模型](data-model.md)、[契约](contracts/profile.md)、[验收指南](quickstart.md)

**路径**：以下路径相对仓库根目录。T001 核对恢复后已有模块的实际路径。清单中的拟定文件名用于定位职责，恢复后的实现如已有等效文件，沿用该文件。

## Phase 1: Setup

- [ ] T001 从可追溯版本恢复 `apps/api/go.mod` 对应的完整 Go 源码、`apps/mobile/pubspec.yaml` 对应的 Flutter 源码、`packages/` 和本地服务配置。依据 `Makefile` 执行 `make check-tools` 和 `make test-build`，将来源版本、实际模块路径和剩余阻塞记入 `specs/003-profile-page/validation/baseline.md`。
- [ ] T002 核验 `specs/002-user-registration/spec.md` 的邮箱密码登录依赖，在 `specs/003-profile-page/validation/baseline.md` 记录正确密码登录、会话恢复、资料就绪、现有密码账户 UUID 保持、离线本机退出所需能力及当前会话注销范围。若恢复的版本仍用验证码，先完成 002 对齐再继续。

## Phase 2: Foundational

- [ ] T003 在 `apps/mobile/lib/screens/profile_screen.dart` 建立可独立挂载的账号级辅助页和已登录路由入口，复用 `apps/mobile/lib/main.dart` 的认证导航。为个人信息、退出与软件信息预留可单独接入的内容。
- [ ] T004 在 `apps/mobile/lib/auth/auth_controller.dart` 和 `apps/mobile/lib/auth/secure_token_store.dart` 统一会话标识和持久化本机退出状态的读写入口，为当前会话请求、恢复和后台任务提供相同判断。继续复用既有凭据存储，凭据不进入页面或日志。

## Phase 3: US1 查看个人信息（P1）

**独立验收**：用两个账号登录，从时间线、地图和空间选择页打开「我的」，核对姓名、邮箱及返回位置。资料失败可重试，未登录不能打开页面。

- [ ] T005 [P] [US1] 在 `apps/api/test/integration/profile_bootstrap_test.go` 编写本人 bootstrap 契约验收，覆盖无凭据、无空间成员身份、两账户资料隔离以及既有消费者所需响应字段。
- [ ] T006 [P] [US1] 在 `apps/mobile/test/profile/profile_info_test.dart` 定义加载、成功、不可用重试、长字段与旧请求迟到时的界面验收。
- [ ] T007 [US1] 在 `apps/api/internal/auth/bootstrap.go` 扩展既有 `GET /v1/me/bootstrap`，保留 002 响应包络和错误处理。从会话身份读取邮箱，按同一 ID 从 GORM 用户资料读取展示名。返回 UUID 字符串 `user.id` 与非空字符串 `user.display_name`、`user.email`，不接受目标账户 ID，不写入共享缓存。
- [ ] T008 [US1] 在 `packages/api_client/lib/src/client.dart` 与 `apps/mobile/lib/data/api.dart` 按已有 DTO 边界接入 bootstrap。将“加载中、可用、不可用”绑定发起请求时的会话，缺少资料时提示重试，忽略异会话及过期结果。
- [ ] T009 [US1] 在 `apps/mobile/lib/screens/profile_screen.dart` 展示当前用户的只读用户名和完整邮箱，支持加载、重试、长字段和读屏。资料请求不阻塞页面内其他操作。
- [ ] T010 [US1] 在 `apps/mobile/lib/screens/space_screen.dart`、`apps/mobile/lib/screens/spaces_screen.dart` 接入三个来源页的一次操作入口。保持时间线和地图的并列导航，返回恢复原空间、来源页和地图视野，在 `apps/mobile/integration_test/profile_navigation_test.dart` 执行入口验收。

## Phase 4: US2 退出登录（P1）

**独立验收**：在线和离线各退出一次，检查返回、应用重启、切换账号、另一设备会话及迟到的任务结果。

- [ ] T011 [P] [US2] 在 `apps/mobile/test/profile/profile_logout_test.dart` 定义确认、取消、连点、离线、重启隔离及迟到结果验收，验证清理失败时旧照片仍不可见。
- [ ] T012 [US2] 在 `apps/mobile/lib/auth/auth_controller.dart` 和 `apps/mobile/lib/auth/secure_token_store.dart` 实现单次退出。先失效本机会话并阻断恢复，再清理凭据和当前账号资料。在线仅使用已核验的当前会话注销，离线或远端失败仍完成本机退出，不留凭据重试。
- [ ] T013 [US2] 在 `apps/mobile/lib/background/share_scheduler.dart`、`apps/mobile/lib/sharing/auto_share.dart` 和 `apps/mobile/lib/widgets/photo_image.dart` 接入会话检查、在途请求取消及私有图片缓存清理。前后台发起请求前均核对会话，迟到结果不得复活旧状态；删除失败时隔离访问并保留待清理标记供重启重试。保留已发布内容、空间成员关系和其他设备的会话。
- [ ] T014 [US2] 在 `apps/mobile/lib/screens/profile_screen.dart` 和 `apps/mobile/lib/main.dart` 接入退出确认、取消和单次处理反馈。本机会话不可恢复且旧内容不可见后，替换受保护导航栈并返回登录页。
- [ ] T015 [US2] 在 `apps/mobile/integration_test/profile_logout_test.dart` 验收双账号切换、双设备会话隔离、网络失败、在途分享及退出后按返回键或从旧入口访问。记录原账户照片和空间仍可在重新登录后访问。

## Phase 5: US3 软件信息（P2）

**独立验收**：在 iOS 和 Android 对照实际安装包版本，断网后重复查看，并测试最大字号和读屏。

- [ ] T016 [P] [US3] 在 `apps/mobile/test/profile/app_info_test.dart` 用可替换的安装包元数据来源定义离线、版本及构建号的显示验收。
- [ ] T017 [P] [US3] 在 `apps/mobile/lib/profile/app_info.dart` 接入本机元数据，复用已有安装包读取能力。需要新依赖时在 `apps/mobile/pubspec.yaml` 记录经核验的双平台依赖。输出名称、版本号和构建号，版本与构建号按文本展示，离线可读。
- [ ] T018 [US3] 在 `apps/mobile/lib/screens/profile_screen.dart` 展示 Daily Gallery、当前安装版本号及构建号。保持软件信息独立可读，并在 `specs/003-profile-page/validation/mobile.md` 记录两端离线比对、读屏及最大字号验收。

## Final Phase: 联合验收

- [ ] T019 [P] 在 `specs/003-profile-page/validation/mobile.md` 汇总 iOS 和 Android 验收结果及截图，覆盖三个入口、资料故障、退出确认、安全区域和遮挡，并回查时间线、地图以及系统返回。
- [ ] T020 [P] 通过现有 `Makefile` 和 `scripts/image.mjs` 执行格式、分析、测试、API 集成、镜像构建和冒烟，在 `specs/003-profile-page/validation/checks.md` 记录实际命令、版本、结果和阻塞。
- [ ] T021 在本机通过 `scripts/image.mjs` 或 T001 确认的现有部署入口验收 2.3.0 的本地替换流程。新版本通过健康、就绪及真实依赖检查后，按项目和服务清除旧容器，再清除可确认归属且无其他容器引用的旧镜像。保留持久卷、依赖和其他项目资源。在 `specs/003-profile-page/validation/docker.md` 记录版本、摘要、前后清单、恢复旧版本的方式以及失败时保留旧版本资源的结果。

## Dependencies & Execution Order

- T001 → T002 → T003 / T004。两项基础工作完成后可分别实现三条用户故事。
- US1：T005 / T006 可并行，然后 T007 → T008 → T009 → T010。
- US2：T011 → T012 → T013 → T014 → T015。
- US3：T016 / T017 可分别开展，接入页面的 T018 在其后。
- T009、T014、T018 共享页面文件，逐项合入。各故事可在共用页面壳内独立验收。
- 三条故事完成后，T019 和 T020 可并行，T021 使用 T020 验证的镜像。

## Parallel Examples

- US1：分别准备 Go 契约测试和 Flutter 资料显示测试。
- US2：编写退出回归时可并行进行 US1 的后端响应实现。
- US3：独立准备版本显示测试与本机元数据读取，最后接入共用页面。

## Implementation Strategy

先核验 001/002 基线，以 US1 的只读个人信息作为首个可演示增量。随后加入 US2 的本机退出与隐私清理，再加入 US3 的版本展示。三个故事和本地 Docker 验收全部通过后收尾。
