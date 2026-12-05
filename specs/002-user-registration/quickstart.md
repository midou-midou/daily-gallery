# 注册功能实施后验证指南

以下命令已在本地 macOS + Docker + 自带 Flutter/Go 工具链上逐条执行；每条的实测结果记录在 `validation/` 下的对应文档中。API 现在是 Go（`apps/api`），不再是 Dart/Shelf。

## 前置

Flutter3.47.0/随附Dart、Node24.22.2、pnpm11.3.0、Go1.27.3、Make、Docker；iOS/Android运行环境及邮件测试收件箱。Go/GORM依赖需go.mod/go.sum固定，现有已验证账户/照片样本保留。

本地supabase启用email confirmations、最短密码15、required characters为空、6位OTP/3600s/60s重发，新增confirmation模板输出Token，保留magic_link模板供已验证OTP登录。重启服务不会替代生产配置发布。必须锁定Auth镜像摘要并验证Admin create指定UUID及resend signup流程。

环境注入DATABASE_URL、SUPABASE_URL、发布公钥/JWKS、AUTH_INTERNAL_URL（私网）、服务器secret、REGISTRATION_RECEIPT_KEY与target arch；客户端仅API URL/公开Auth key。秘密不打入镜像/客户端，不将原密码写.env。

## 命令入口

```sh
make check-tools                 # 校验 Node/pnpm/Flutter/Dart/Go 版本（含有效 Go 工具链）
make bootstrap                   # pnpm install + go mod download + flutter pub get
make services-up                 # 启动本地 Supabase（需 Docker）
SUPABASE_INTERNAL_URL=http://127.0.0.1:54321 make migrate
make dev-api                     # Go API，监听 0.0.0.0:8080
make run-ios                     # 或 make run-android（需已连接设备/模拟器）
```

仅空白一次性测试数据库可执行make db-reset ENV=local。已有数据使用版本化迁移命令make migrate ENV=local，不清库迁移。浏览本地收件箱取得注册确认码，确认邮件而不是登录magic_link邮件。

```sh
make format-check                # dart format + gofmt
make analyze                     # dart analyze + go vet
make test                        # Go 单测 + Flutter widget/golden/controller 测试
make test-integration PACKAGE=api   # 迁移 + internal/compat/integration（真实 Auth + PostgreSQL）
make test-race PACKAGE=api
make registration-e2e            # 上述注册相关套件 + 合成账户清理（无设备阶段会列出阻塞）
make test-build                  # Pub 已去掉 api、锁文件、Go 构建、CI 仅调 Make
make gateway-check               # 校验自托管 Auth compose 文件
make image-build PACKAGE=api
make container-smoke PACKAGE=api
```

设备端 E2E（需模拟器/真机）：

```sh
cd apps/mobile
flutter test integration_test/registration_test.dart -d <device-id>
flutter test integration_test/registration_validation_test.dart -d <device-id>
flutter test integration_test/registration_recovery_test.dart -d <device-id>
flutter test integration_test/registration_performance_test.dart -d <device-id>
```

Makefile经pnpm包装调用Go及Flutter，API不再作为Pub成员。build PACKAGE=api产出Go二进制；容器测试必须使用将交付的镜像、非root、runtime配置、健康/就绪、数据库与优雅停止及重启恢复。发布还需make build-ios与make build-android各自签名验证。

## 验收场景

| 场景 | 操作 | 必须观察 |
| --- | --- | --- |
| 正常注册 | 新邮箱四字段合法，取得signup确认码并验证 | UUID与username一致，未验证不进空间，验证且profile-ready后进入 |
| 客户端校验 | 共同样例边界/确认不一致/改原密码 | 全部字段错误正确，本地无效零提交，≤300ms更新 |
| 绕过前端 | 非法编码/JSON、合法编码的无效字段、8KiB超限分别提交 | 分别400/422/413，零Auth创建/旧资料修改 |
| 密码字节 | 15/72ASCII，24中文，25中文，emoji边界 | 按码点下限和UTF-8字节上限一致，不截断 |
| 重复邮箱 | 已验证/未验证两类，大小写变体+不同密码用户名 | 同形202；原密码和username不变；不普通signup |
| 原密码保持 | Admin create→resend signup→verify email | 原密码仍可通过Auth内部凭据测试，无密码登录UI新增 |
| OTP兼容 | 已验证用户登录；未确认用户返回登录；旧客户端/原始Auth发码 | 正常OTP不丢失；注册密码不清空；无法保护未确认密码则发布失败 |
| 超时恢复 | 创建前/外部成功后/资料写入前崩溃，确认页返回重填两次密码并同key继续；已创建时重填不同密码 | 未创建能恢复完成，同candidate UUID；已有密码不覆盖；所有邮箱均有相同重填入口 |
| 资料失败 | Auth成功后DB故障，验证后bootstrap | PROFILE_PENDING不进空间，恢复后保留最初username |
| Unicode/UI | Unicode15.0.0分段、Emoji15.0 RGI、纯不可见字符、30个家庭Emoji、字体放大/键盘/读屏 | 两语言一致，复杂合法用户名完整存库，旧名字/外键保留，两端无挡与焦点标签可用 |
| 保密 | 抓取测试日志、APM、DB临时行，退出页面/重启 | 无密码/确认/OTP/receipt泄露，不恢复密码 |
| 反枚举/限流 | 新/已有/未知邮箱与无效receipt对照 | 结构、状态及通用语义一致，无存在性错误；冷却和重启限流有效 |
| 业务迁移回归 | 原空间/邀请/发布/地图/媒体/过期/退出访问 | Go与原有效行为兼容，24h/168h和私有权限不退化 |

记录设备/系统/版本、Auth镜像digest、命令退出码、双端截图、每个失败注入位置、用户名与身份对照及密码有效性断言（不记录密码）。两平台按SC-001–006量测：首次完成率、校验延迟、5s受理p95、并发唯一性和无秘密持久化。

## 发布门禁

Go迁移与镜像、Auth确认配置、未确认账户OTP不会清密的部署防线必须完成才可发布。生产选用私网自托管Auth：客户端SUPABASE_URL统一指向Go白名单认证网关，原始Auth端口不暴露；POST /auth/v1/otp亦受控，新旧客户端均不得触发未确认账号MagicLink清密。迁移保留UUID并验证issuer/旧session行为；测试直接原始/signup/admin/resend不可达。不能仅凭新页面不调用错误方法就勾选。部署自托管Auth、身份备份迁移与密钥配置必须在正式上线前完成，本阶段不执行。
