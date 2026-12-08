# Implementation Plan: 我的页面

**Branch**: `003-profile-page`（Spec Kit 功能标识，当前 Git 分支为 `main`） | **Date**: 2026-12-05 | **Spec**: [spec.md](spec.md)

**Input**: `specs/003-profile-page/spec.md`

## Summary

增加账号级「我的」页面，复用 002 会话与账户资料入口读取用户名和邮箱。三个来源页共用同一路由，返回时恢复原空间导航。退出集中处理当前设备的会话、后台任务与私有缓存。软件版本取自当前安装包。

## Technical Context

- **语言与版本**：Flutter 3.47.0、Go 1.27.3，Node 24.22.2 与 pnpm 11.3.0 用于工作区编排，按仓库固定配置核验。
- **依赖**：现有认证客户端、安全存储、导航、设计系统、后台分享和 Go API。后端沿用 GORM 的用户资料读取。安装包元数据优先复用已有双平台能力。
- **存储**：复用认证身份及现有用户资料。无新增数据库表或迁移。清理当前会话私有缓存，不触碰服务端照片和成员关系。
- **目标平台**：iOS 15+、Android API 24+，Go 后端部署到本机 Docker。
- **范围与验收**：单个辅助页、三个入口和共用退出流程。一次操作进入，跨账号结果零泄露，版本与构建号和安装包一致。
- **实施前依赖**：当前工作区缺少完整 Go 服务、Flutter 应用、公共包和 Supabase 部署目录。恢复并核验 001/002 可运行基线后，按 002 澄清后的邮箱密码登录设计对齐会话和 bootstrap。已有邮件验证码契约不能作为最终验收基线。

## Constitution Check

| 章程 2.3.0 | 规划与设计复核 |
|---|---|
| I、III 客户端、后端及共享边界 | Flutter 共享页面，Go 判定身份并使用 GORM 读取资料。为 bootstrap 新字段定义跨语言样例，旧消费方仍可读取原字段。 |
| II、IV 双端及风险验收 | 两端分别测试导航、离线退出、后台分享和安装包信息。API 验证本人资料与未登录响应。 |
| V 实现范围 | 复用会话、资料端点和空间导航；无新增资料表、编辑入口或账号迁移功能。 |
| VI 视觉 | 复用设计系统的背景、文字、间距、圆角和触控尺寸。两端截图覆盖页面、资料失败和退出确认，并复核地图和时间线的入口及遮挡。 |
| VII 工作区及 Docker | 复用 Makefile 检查，后端本地通过 Docker 部署。就绪后按项目和服务清理旧容器及镜像，保存清单、镜像版本及摘要。 |

设计复核无章程例外。运行验收待恢复基线、准备 Docker 依赖和双平台设备后执行。

## Project Structure

### Documentation (this feature)

- [研究记录](research.md)
- [数据模型](data-model.md)
- [界面与接口契约](contracts/profile.md)
- [验收指南](quickstart.md)

### Source Code (repository root)

恢复源码后在既有模块中定位对应入口。

- `apps/mobile/`：共用「我的」页面、认证退出、三个导航入口和双端验收。
- `apps/api/`：认证后的 bootstrap 资料响应、契约样例和鉴权回归。
- `packages/api_client/`、`packages/domain/`：仅在既有 bootstrap 消费方所需的范围内补充邮箱映射。
- `packages/design_system/`：复用共享组件和视觉规范。
- `Makefile`、`scripts/`：沿用既有工作区与 Docker 命令。将部署清理纳入项目部署流程，区分冒烟和正式本地替换。

**Structure Decision**：沿现有 monorepo 和会话生命周期扩展。先对齐 002 认证基线，再接资料和导航，实现退出清理，最后执行两端及本地容器验收。
