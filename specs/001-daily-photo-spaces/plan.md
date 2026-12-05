# Implementation Plan: 每周照片时间线与沉浸式地图空间

**Branch**: `001-daily-photo-spaces`（setup_plan 返回的功能标识；当前目录无 Git，未创建分支） | **Date**: 2026-10-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/001-daily-photo-spaces/spec.md`

## Summary

实现 Flutter iOS/Android 私人照片空间：成员每连续 24 小时随机或手动分享一张；时间线和全屏地图展示发布未满 168 小时的内容。Dart Shelf API 统一权限、事务名额和媒体读取，Supabase 提供身份、PostgreSQL 与私有存储。公共业务、API 客户端和设计系统使用 Dart 包共享；pnpm 编排，根 Makefile 作为统一入口。

## Technical Context

**Language/Version**: Flutter 3.47.0 stable 与随附 Dart；Node 24 LTS、pnpm 11.3.0 用于仓库工具。补丁与依赖通过锁文件固定，不声称最新。

**Prerequisites**: 实施前须在维护者机器安装 Flutter 3.47.0（随附 Dart）与 Node 24 LTS；当前主机仅有 Node 22.22.3 且 PATH 无 Flutter/Dart，T001 必须先把这项记为阻塞并完成升级。Volta 以 `package.json` 的 `volta` 字段固定版本，`.node-version` 仅对 fnm/asdf 生效。Flutter 3.47.0 须在 bootstrap 时验证可获取并记录校验和，不可获取时记录阻塞，不得静默改用 latest。

**Primary Dependencies**: photo_manager、workmanager、flutter_map、http、supabase_flutter、flutter_secure_storage；服务端 shelf、postgres、supabase、image。详见 [research.md](research.md)。

**Storage**: Supabase PostgreSQL / Auth / 私有 Storage；设备仅存本地相簿 ID、设置、会话安全存储及受生命周期管理的媒体临时文件。

**Testing**: dart test、flutter test、integration_test、真实 PostgreSQL 并发与本地 Storage 集成测试；iOS/Android 真机权限/后台验证；截图与人工视觉验收。

**Target Platform**: iOS 15+、Android API 24+；Dart API 运行于 Linux 容器，iOS 发布构建使用 macOS/Xcode。

**Project Type**: pnpm + Pub 双工作区 monorepo；一个双平台客户端、一个 Dart API，三个公共包。

**Performance Goals**: 100 张有效照片时两页 p95 可操作内容 ≤3s；≤10MB 测试图片发布 p95 ≤60s；24h 名额、168h 拒读零越界。

**Constraints**: 后台尽力执行，恢复后仅一次；私有媒体不提供直接读取 URL；关闭位置共享必须消除文件元数据泄露；成员退出不删除名额。

**Scale/Scope**: 首版两个主页面；以单空间 100 张有效照片为性能验证基线，不添加人数/照片业务上限。实际容量在实施压测中报告。

## Constitution Check

| 原则/门禁 | Phase 0 前 | Phase 1 后设计证据 |
| --- | --- | --- |
| I Flutter/Dart | 通过 | 移动端、服务端和公共业务均使用 Dart |
| II 双平台 | 通过 | 权限、后台、地图和发布构建分别验收 |
| III 共享边界 | 通过 | domain 不依赖平台；design_system 不依赖应用；api_client 纯 Dart 且令牌存储经 TokenStore 端口注入；显式无环包图 |
| IV 风险验证 | 通过 | 事务并发、GPS 字节、到期拒读、邀请撤销集成验收 |
| V 简单实现 | 通过 | 单 API 与同部署 worker，无消息总线和额外状态框架 |
| VI 两套视觉参考 | 通过 | 共享 token，地图白色控件/黄色标记，两端实际截图门禁 |
| VII monorepo/Makefile | 通过 | pnpm 包装脚本 + Pub workspace；Makefile 统一入口 |

设计复核通过，无豁免。上述通过仅表示方案符合宪章；源码、构建、测试及真机视觉尚未执行。不可将缺少 Flutter/Dart 或凭据解释为双平台交付通过。

## Project Structure

### Documentation (this feature)

```text
specs/001-daily-photo-spaces/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── checklists/requirements.md
└── contracts/
    ├── api.md
    └── mobile-build.md
```

`tasks.md` 由后续 speckit-tasks 生成，本阶段不创建。

### Source Code (repository root)

以下为拟建结构，当前尚无应用源码。

```text
apps/
  mobile/                  # Flutter; ios/, android/, lib/, integration_test/
  api/                     # Shelf API, worker, tests, package.json 包装脚本
packages/
  domain/                  # 纯 Dart DTO、24h/168h/坐标验证
  api_client/              # 纯 Dart HTTP 客户端，依赖 domain
  design_system/           # Flutter token/卡片/浮控件，依赖 domain（如需）
supabase/                  # 本地服务配置、数据库迁移、测试种子
scripts/                   # 工作区编排、工具检查、契约验证
Makefile
package.json
pnpm-workspace.yaml
pnpm-lock.yaml
pubspec.yaml               # Pub workspace 根
pubspec.lock
```

**Structure Decision**: apps/mobile 依赖 domain、api_client、design_system；apps/api 依赖 domain；api_client 依赖 domain。每个单元具备 package.json 包装脚本与 pubspec.yaml，pnpm 显式表达脚本拓扑，Pub 管理实际 Dart 导入；Flutter 公共包检查用 Flutter，纯 Dart 包用 Dart。后端私有设施不暴露给移动端。api_client 只定义 TokenStore 端口，令牌的实际安全存储由 apps/mobile 用 flutter_secure_storage 实现并注入，api_client 不依赖 Flutter 或平台插件。

## Implementation Sequence

1. 固定工具链与双工作区；提供 Makefile 和按包命令，建立 domain 契约及设计 token。
2. 本地身份/数据库/私有桶；迁移与事务发布、鉴权媒体、清理任务；先验证并发/撤权/到期。
3. 移动端登录、空间/邀请、相簿与手动/自动分享调度；前台恢复为可靠兜底。
4. 同一 photo store 驱动时间线和地图；位置管理、同点多图、加载/错误/空状态。
5. 两端端到端、七天测试时钟、EXIF 隐私、截图/性能与发布构建验收。

任务切片约束：基础种子仅依赖core表，Photo迁移后再生成到期照片；US2先验证持久名额，真实退出重加流程由US4验收。创建者退出限制按spec.md执行，原始资源摘要的本人读取/成功更新契约见data-model.md与contracts/api.md。

需求映射：FR-001/019/020 → 身份空间；FR-004–011/013/022 → 发布状态机；FR-003/012 → 时间线和过期；FR-014–018 → 地图与位置；FR-002/021/023 → 双平台界面及异常。验收入口见 quickstart.md。

## Complexity Tracking

无宪章违例。pnpm 与 Pub 各负责一个生态，Makefile 只编排不重复业务；Dart API 媒体网关是即时撤权及过期拒读所需，定时清理不能替代它。
