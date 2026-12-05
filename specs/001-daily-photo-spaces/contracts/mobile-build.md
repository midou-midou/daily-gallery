# 移动端与构建入口契约

## 页面与状态

- Shell 仅 Timeline / Map 两个主页面，选空间后切页不丢失空间。邀请、相簿、模式、发布和位置编辑均用辅助页面或圆角浮层。
- PhotoStore 按 space_id 隔离，持有 itemsById、时间线cursor、地图视口cursor、server time anchor；共享到期过滤、位置更新和退出清空逻辑。翻页不能覆盖其他有效页，刷新按id合并。本地媒体临时文件与缩略图缓存由 PhotoStore 随到期、退出空间和冷启动清除。
- Timeline：loading / content / empty / retryable_error；按发布时间倒序并按显示时区分组，排序依据不受时区影响。大图查看完整照片。
- Map：loading / markers / no_located_photos / tile_error；白色圆形浮控件，黄色描边照片标记，底部白色胶囊切页；同点多图展开可操作列表。保留提供方署名，关闭详情恢复地图。
- ShareController：manual_waiting / not_due / selecting / uploading / complete / failed / waiting_conditions / paused。automatic事件来自首次启用、前台恢复、网络恢复、后台回调，全部进入同一串行调度器。账号退出、撤权、来源改动和离开空间取消旧任务。
- LocalMediaRepository 封装相簿分页、limited权限、照片拍摄位置和HEIC转码；不暴露当前位置API。相簿去重采用asset ID唯一集合，等概率抽取，按data-model.md的source-sha256-v1计算原始资源文件摘要，通过本人sharing.last_content_digest跨设备排除同一原文件；不以不同设备asset ID直接比较。
- 自动与自动位置开关默认关闭，首次说明可见人群及七天；手动确认预览显示坐标可移除，缺坐标可跳过或手选。
- 离线冷启动不展示共享媒体；进程内可信 server_now+单调时钟锚只用于到期裁剪，不决定服务器名额。后台恢复先校时与校验成员。

## 视觉检查

token 与控件来自 design_system；卡片大圆角、浅色留白、黑色提交按钮；地图底图铺满、白色悬浮按钮、黄色标记。两端截图覆盖中文放大、最底项、安全区域、水域/道路背景、选中及同点多图、空/错状态。不增加图示中的骑行或扫码功能。

## Makefile 计划入口

这些是实施后必须存在的契约，当前文件不是已实现命令。

| 目标 | 行为 |
| --- | --- |
| make help | 输出目标、PACKAGE可选值及前置工具 |
| make bootstrap | 工具校验（Node 24、Flutter 3.47.0，版本不符即失败）；pnpm frozen-lockfile；根Flutter pub get并验证锁未漂移 |
| make format-check / analyze / test PACKAGE=domain | 只检查指定单元，识别Dart/Flutter工具；未指定检查全部，公共包变更测试必须包括消费者 |
| make build PACKAGE=api | domain先检查，dart compile exe输出到apps/api/build/ |
| make build-ios | Flutter release IPA，须macOS/Xcode/签名配置，输出apps/mobile/build/ios/ipa/ |
| make build-android | release appbundle，须Android SDK/签名，输出apps/mobile/build/app/outputs/bundle/release/ |
| make build | 检查共享包并构建api+iOS+Android，任一缺失失败，不静默跳过 |
| make clean PACKAGE=... | 仅清理该包已声明生成物；不删锁、源码、凭据、设备图片或服务数据 |
| make services-up / services-down | pnpm exec supabase start/stop；不得默认重置数据库 |
| make db-reset ENV=local | 显式本地重置迁移和测试种子，禁止用于生产 |
| make dev-api / run-ios / run-android | 使用本地配置运行；不得把服务端secret编入客户端 |
| make test-integration / test-e2e PLATFORM=... | API真实依赖集成及指定设备流程；失败返回非零 |
| make fixtures ENV=local SCENARIO=expiry | 仅本地生成边界测试数据，不提供生产改时接口 |

Makefile委派pnpm根脚本，根脚本按domain→api_client/design_system→mobile与domain→api依赖图执行各包包装脚本。纯源码包仅检查不生成伪构建产物。pnpm脚本必须设置明确的工作目录，发布构建前先运行受影响包的检查与消费者测试。默认build为release，编译模拟器用单独开发目标不能冒充发布成功。

pnpm 11.3.0、Flutter3.47.0、Node24须由版本配置固定；首次实施锁定所有精确依赖，提交pnpm-lock.yaml和根pubspec.lock。CI只调用这些目标，Dart/Flutter检查在正确包目录执行；本地与CI不维护第二套命令链。
