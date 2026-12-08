# Implementation Plan: 邮箱注册与密码登录

**分支** `main` · **Spec Kit 功能** `002-user-registration` · **日期** 2026-12-05 · [功能规格](spec.md)

## Summary

Flutter 登录入口改用邮箱和密码，保留四字段注册和逐字段校验。Go API 统一处理注册、密码登录和资料就绪校验。Supabase Auth 管理身份、密码及会话，GORM 管理应用资料与注册恢复状态。注册完成后提供前往登录入口，已有密码账户继续使用原身份和凭据。

## Technical Context

| 项目 | 计划 |
|---|---|
| 工具链 | 沿用仓库声明的 Flutter 3.47.0 及随附 Dart、Go 1.27.3、Node 24.22.2、pnpm 11.3.0。恢复构建基线后从锁文件记录 GORM 与各驱动的固定版本。 |
| 依赖与存储 | Flutter 复用现有 Auth 客户端、安全会话存储及主题。Go 使用现有 HTTP 路由、Supabase Auth 私网接口及 GORM/PostgreSQL。依赖、对象和数据库持久卷独立于 API。 |
| 平台 | 沿用 iOS 15+、Android API 24+ 的规格基线，恢复工程后核对部署目标。API 使用匹配本机架构的 Linux 镜像，发布记录目标架构。 |
| 验证 | Dart/Go 共同校验样例，Flutter 组件与双端集成，Go race、真实 PostgreSQL/Auth 并发与故障恢复，交付镜像冒烟。 |
| 性能 | 90% 首次使用者两分钟内完成注册并找到登录入口。字段反馈 ≤300 ms，95% 正常网络提交五秒内显示完成或可恢复状态。 |
| 范围 | 登录、注册和结果页面及相应后端。已有密码账户、照片、邀请、地图和清理任务纳入回归。 |

## Constitution Check

| 章程 2.3.0 门禁 | 设计复核 |
|---|---|
| I、III、V 技术栈与边界 | Flutter 共享页面与逻辑，Go 权威校验和会话门禁，GORM 负责应用数据访问、版本化迁移和并发控制。跨语言使用共同样例。复用现有 Auth 和应用导航。 |
| II、IV、VI 平台和视觉 | 保持现有白底、近黑胶囊按钮、字号、间距与圆角体系。iOS 与 Android 分别测自动填充、安全区域、键盘、200% 字体、读屏、截图及签名产物。按章程覆盖时间线、地图及受影响界面。 |
| VII 构建与部署 | 根 Makefile 经 pnpm 编排，依赖由 Pub 和 Go Modules 解析。交付本地 Docker 版本，按项目和服务清理已替换容器和旧镜像，并记录摘要和清理结果。 |

设计符合章程，实施与验收尚待执行。当前检出仅有 API 模块声明，移动端、公共包和部署目录缺失。恢复完整且可追溯的源码与锁文件是实施前置条件。

## Project Structure

```text
apps/api/                    Go HTTP、Auth 适配、GORM 数据访问、Dockerfile
apps/mobile/                 Flutter 登录注册、iOS 和 Android 工程
packages/domain/             Dart 表单规则
packages/api_client/         Dart 注册与登录协议
contracts/registration/      Go 与 Dart 共同样例
supabase/migrations/         版本化迁移
deploy/                     私网 Auth 和本地 Docker 部署
specs/002-user-registration/ 计划、研究、数据模型、契约和验收指南
```

目录沿用原计划和仓库工作区声明。Mobile 依赖 Domain 与 API Client，Go 与 Dart 分别消费共同样例。纯源码 Dart 包通过消费应用构建验证。

## 实施顺序

1. 找回 002 验收对应的 Go、Flutter、迁移及 Docker 源码，恢复锁文件。核对当前 Auth 镜像版本、网关、会话格式及旧账户资料。复跑已有照片业务和工作区构建，先记录基线。
2. 固定共享校验样例及协议，增加可向前兼容的 GORM 迁移和注册恢复机制。验证并发、身份创建响应丢失、资料失败、重启及既有凭据保留。
3. 接入服务端管理员创建和私网密码认证，完成资料门禁与会话交接。下线旧注册邮件、状态重发和验证码登录入口，保留需要的会话刷新和退出能力。
4. 更新 Flutter 登录、注册、完成及重试界面。分别验证 iOS 和 Android，收集性能、易用性、功能和视觉证据。
5. 用将交付的 Docker 镜像执行实际依赖集成和本地替换，完成双平台签名构建与发布验收。

## 本地 Docker 部署

沿用独立的 Supabase/PostgreSQL 和对象存储服务及其持久卷。Go API 通过同一私网访问依赖，对宿主发布可配置端口，沿用 8080 开发默认值。容器以非 root 运行，运行时注入配置和密钥。初始资源预算为 1 CPU、512 MiB，冒烟与基准后记录实值。长期运行容器采用 `unless-stopped` 重启策略。

使用多阶段 Dockerfile 和 `.dockerignore`，固定基础镜像版本和摘要。以源码版本标记镜像，记录架构、可重取位置和摘要。执行独立的版本化迁移，核对上一镜像与新结构的兼容性。构建或健康、就绪检查失败时保留上一成功版本。切换并验证鉴权及持久数据后，按项目和服务标签清理旧运行及停止容器，再删除已替换的本项目镜像版本。保留数据库、对象存储、持久卷、依赖镜像及其他项目使用的镜像。回滚从记录位置按摘要获取旧镜像，或重建并核对摘要，确认数据库兼容后重建容器。

## 设计产物

[研究决策](research.md) · [数据模型](data-model.md) · [认证接口](contracts/registration-api.md) · [校验契约](contracts/validation.md) · [验收指南](quickstart.md)
