# Implementation Plan: 邮箱密码注册与表单校验

**Branch**: `main`（实际Git分支；setup_plan返回功能标识002-user-registration，未切换分支） | **Date**: 2026-11-10 | **Spec**: [spec.md](spec.md)

**Input**: `specs/002-user-registration/spec.md`

## Summary

为现有Flutter登录入口增加邮箱、用户名、密码及二次确认注册，客户端与Go后端按共同样例校验。继续使用Supabase密码存储和邮箱验证，通过Go协调Admin新建身份、signup确认邮件及GORM资料恢复；重复注册不修改旧身份。先将仍为Dart的现有API迁移到Go/GORM及Docker交付，以满足宪章2.1.0。

## Technical Context

**Language/Version**: 客户端沿用Flutter3.47.0/随附Dart及现有pubspec.lock；后端目标Go1.27.3。当前Go命令1.26.5，实施需固定升级；pnpm11.3.0、Node24.22.2。

**Primary Dependencies**: 现有supabase_flutter、http、flutter_secure_storage；校验使用characters；后端net/http、GORM及PostgreSQL driver、uniseg、JWT/JWKS实现。Go依赖在首次实施时固定到go.mod/go.sum并审阅，不使用浮动latest。

**Storage**: 现有Supabase Auth及PostgreSQL users；新增registration_intents/registration_receipts，不存密码或确认密码；现有照片Storage不改变访问语义。

**Testing**: Dart单元/Flutter组件与integration_test；Go单元、httptest、真实PostgreSQL/Auth并发集成、race；Docker交付镜像冒烟；两平台截图及辅助功能验证。

**Target Platform**: 既有iOS15+/Android24+；Go Linux容器amd64/arm64按目标部署构建，开发宿主macOS arm64。

**Project Type**: pnpm monorepo + Dart Pub workspace + 一个Go API module。

**Performance Goals**: 字段错误≤300ms；正常网络p95提交在5s内得到受理或可恢复状态；首次填写2分钟内完成率≥90%。

**Constraints**: 密码≥15码点且UTF-8≤72字节，不trim；邮箱不枚举；无旧凭据覆盖；确认邮件与登录OTP区分；未验证或资料未ready不进入空间。

**Scale/Scope**: 一个注册辅助页面及确认流程；保留OTP登录；不增加密码登录页/改密/找回。既有API原位语言迁移是宪章前置，保留照片业务和接口兼容。

## Constitution Check

| Gate | Phase0现状 | Phase1设计复核 |
| --- | --- | --- |
| I Go/GORM与Flutter | 现有Dart API不符合 | 计划强制先迁移API再验收注册，不能在Dart后端增加注册实现 |
| II 双平台 | 已有平台目录 | 两端字段、确认、失败、键盘/字体放大独立验收 |
| III 跨语言共享 | 旧API直接依赖Dart domain | Go移出Pub workspace；Dart/Go通过接口与共同样例一致性测试共享规则 |
| IV 风险验证 | 注册尚无测试 | 并发/重复/超时、旧密码不变、资料恢复、确认门禁均设计测试 |
| V 简单职责 | 单个既有API | 同目录Go服务，无第二注册微服务；身份沿用Auth |
| VI 视觉 | 已有设计包 | 大圆角、浅色、黑色提交；实际截图验收 |
| VII 工作区/构建 | workspace runner仍是Dart API | kind=go、go.mod/go.sum、Make委派检查/测试/build与image-build |
| Docker | 未发现API Dockerfile | 多阶段、非root、运行时配置、健康/就绪、终止与重启测试 |

设计门禁通过，无宪章豁免；现有实现不合规事项已转为实施阻塞前置，不能把此表当作代码已通过。若任务未包含Go迁移及容器门禁，不得开始注册交付。依赖提供方不满足邮件/密码保持测试时应停止发布并修订方案。

## Project Structure

### Documentation (this feature)

```text
specs/002-user-registration/
  spec.md
  plan.md
  research.md
  data-model.md
  contracts/registration-api.md
  contracts/validation.md
  quickstart.md
```

后续tasks.md由speckit-tasks生成。

### Source Code (repository root)

```text
apps/api/
  go.mod, go.sum, package.json, Dockerfile, .dockerignore
  cmd/server/main.go
  internal/auth/                  # JWT/verified/registration/OTP协调
  internal/validation/registration.go
  internal/registration/           # service、intent、receipt、Auth gateway
  internal/users/                  # GORM profile，不每请求覆盖用户名
  internal/spaces/, invites/, photos/, storage/, worker/
  internal/http/                  # 保留既有业务路由与响应
apps/mobile/lib/
  screens/login_screen.dart        # 真实现有路径
  screens/register_screen.dart
  screens/registration_verify_screen.dart
  auth/auth_controller.dart
  auth/registration_controller.dart
packages/domain/lib/src/registration_validation.dart
packages/api_client/lib/src/registration_api.dart
contracts/registration/validation-cases.json   # 实施阶段生成共同样例
contracts/registration/unicode/manifest.json  # Unicode15.0.0 / Emoji15.0版本与校验和
supabase/migrations/202611100000_auth_code_limits.sql
supabase/migrations/202611100001_registration.sql
supabase/templates/confirmation.html
deploy/auth-gateway/                # 私网自托管Auth与源站不可绕过配置
scripts/workspace.mjs, check-tools.mjs, bootstrap.mjs
Makefile
```

**Structure Decision**: 原apps/api/lib Dart实现经全路由兼容验收后删除，Go API不导入Dart domain。根pubspec移除apps/api，保留4个Flutter/Dart单元；pnpm保留@daily-gallery/api包装Go命令。新公共注册HTTP客户端必须支持匿名请求，不能沿用当前client强制Bearer的私有方法；已登录业务调用不改变。

## Implementation Sequence

1. Go/GORM迁移现有API和清理worker，保留数据库与所有已用路径、24h/168h语义及隐私；当前Dart代码作为行为基线，不新增功能。修复每请求ensureUser覆盖用户名，建立已验证身份与profile-ready门禁；基础阶段建立独立code_service及发码限流，供网关和后续login-code路由复用。
2. 调整Pub/pnpm/Make工具链与Go Docker；契约回归已有照片/邀请/发布；本地Auth配置核验并启用邮箱确认，保留已验证旧用户，不清库迁移；为生产自托管Auth配置私网源站与Go公开认证白名单网关，保持用户UUID并验证旧客户端OTP路径不再清密码。
3. 共同Unicode/邮箱/密码样例 → 两端validator（统一Unicode15.0.0/Emoji15.0数据） → 放宽users旧80码点约束并保留非空 → GORM registration intent/receipt → Admin-only create与signup resend协调、资料恢复、反枚举/限流。
4. 登录入口增加注册表单、匿名客户端、字段生命周期/焦点/错误、注册确认页；注册确认发送resend(signup)，验证email OTP；已验证session且profile-ready才入应用。
5. 故障注入、跨语言样例、两平台端到端/视觉、容器冒烟与SC量测。既有未确认用户走重发确认，不用普通OTP抹掉密码；确认页始终允许返回重填，未完成创建按同key恢复、不改已创建账户密码。请求编码错误400、字段错误422、超限413分别验收。

## Complexity Tracking

无允许的宪章违例。现有Dart API迁移范围虽大但为用户已确定技术栈所需；不另加Go服务绕开。RegistrationIntent用于外部Auth与数据库不原子的恢复，receipt用于无登录状态的通用查询及重发，不持久化密码或完整请求体。
