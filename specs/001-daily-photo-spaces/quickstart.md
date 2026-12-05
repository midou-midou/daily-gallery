# 实施后的启动与验证指南

本文定义未来可运行的验收入口。当前仓库只有规格与设计文档，下面命令尚不能证明功能已实现；先运行 speckit-tasks，再实施。

## 前置环境

- Flutter3.47.0及随附Dart、Node24 LTS、pnpm11.3.0、Make（≥3.81）、Docker运行时。当前主机为Node 22.22.3且无Flutter/Dart，须先安装/升级并验证版本；版本以 `.flutter-version` 与 `package.json` 的 `volta` 字段为准，`make bootstrap` 不符即失败。
- iOS15+真机/模拟器与Xcode签名环境，Android24+真机/模拟器与Android SDK。后台和相簿权限必须至少各有一台真机验证。
- 本地Supabase Auth/DB/Storage、两个测试邮箱（本地邮件收件箱取OTP）。生产需邮件服务、Supabase实例、HTTPS邀请域名关联、地图tile URL/key/attribution及双平台签名。
- 服务端配置：DATABASE_URL、SUPABASE_URL、服务端secret、AUTH_ISSUER/AUDIENCE/JWKS、INVITE_SECRET_KEY、INVITE_BASE_URL；移动端仅配置API_BASE_URL、SUPABASE_URL及publishable key、MAP_TILE_URL/KEY/ATTRIBUTION。服务端秘密不进入dart-define或客户端包。
- 准备两个相簿：重复资产、不同图片、无GPS、有GPS、HEIC、损坏/不可读资产；网络与后台限制可开关。公开GPS测试图不得包含私人家庭地址。

## 启动契约

从仓库根目录运行：

```sh
make bootstrap
make services-up
make db-reset ENV=local
make dev-api
```

另开终端：

```sh
make run-ios
# 或 make run-android
```

Android模拟器API地址使用宿主映射，iOS模拟器用宿主可达地址，真机用受控局域网/HTTPS开发地址。环境文件来源由实施README说明，不在本阶段伪造可复制的秘密值。

## 自动检查与构建

```sh
make format-check
make analyze
make test
make test-integration
make test-e2e PLATFORM=ios
make test-e2e PLATFORM=android
make build PACKAGE=api
make build-ios
make build-android
```

预期：共享包和消费者均通过；服务端可执行文件、签名IPA和AAB各有明确路径。未安装Flutter/Dart或缺少签名时记录失败条件，不把模拟器运行算发布构建。入口详情见 [构建契约](contracts/mobile-build.md)。

## 端到端验收

| 场景 | 操作 | 预期 |
| --- | --- | --- |
| 身份与邀请 | A建空间；B分别用链接/码加入；重置后再用旧邀请；A尝试退出 | B幂等加入；旧两形式失效；加入不自动上传；A不能直接退出且状态不变 |
| 多人分享 | A自动两相簿，B手动选一张；A第二设备尝试分享 | A/B各一张，A并发不会增加名额 |
| 手动等待 | B切手动，取消选图并恢复网络 | 无自动代发，无额外名额消耗 |
| 模式与暂停 | 完成后24h前切模式、暂停恢复、退出重加 | next_share_at保持；已暂停旧attempt不可完成 |
| 权限 | limited授权、撤回/删相簿、选择重叠来源 | 只读授权候选，去重等概率；无候选提示 |
| 后台恢复 | 离线/强制关闭并错过多周期，重开 | 自动最多一张；手动零自动；历史未到期照片仍可见 |
| 两页 | 放入100张7天内样本，有GPS/无GPS/同点图 | 时间线全可访问，地图仅有效带位置集合，聚合可展开 |
| 位置 | 预览移除、补点、修改点、关闭自动位置后分别手动/自动带位置发布 | 地图同步；原发布时间不变；手动确认可带位置，自动带位置拒绝；文件与缩略图解析无GPS |
| 退出撤权 | B退出后请求之前同一个媒体URL | 立即拒绝新请求；A仍看到B未到期历史照片 |
| 7天过期 | 本地生成167h59m59s、168h、前日样本 | 两页/详情/原URL边界一致，前日保留；清理作业删除对象 |
| 依赖故障 | 停止Storage或地图瓦片，继续访问 | 不退回公开读取；地图失败可切时间线；清理失败可重试 |

基础阶段仅加载core身份/成员种子；Photo迁移完成后再加载supabase/seeds/photos.sql。跨设备随机验收准备完全相同原文件，验证本人last_content_digest一致且其他成员不可读、下一轮随机排除上一张；不同重新编码文件按不同资源处理。

到期夹具通过 `make fixtures ENV=local SCENARIO=expiry` 创建，测试时钟只在测试依赖注入中使用；生产无可修改服务时间的路由。并发集成测试用真实DB事务与两个会话，不用sleep凑时间。多页地图测试必须超过100条以验证bbox翻页无遗漏。

## 结果证据

记录两端设备/系统/SDK、命令退出码、媒体边界拒读、对象物理删除延迟、并发成功计数、GPS元数据检查结果及UI截图。量测两页p95≤3s和≤10MB发布p95≤60s，记录样本数与网络条件，不以一次截图证明性能。原图对比须确认设备文件不变。

两套参考图的视觉验收按宪章执行；后台非准点不是通过理由，必须验证恢复触发有效。地图生产许可、地区网络、邀请域名和签名是发布前置，不在本地模拟器验收中自动视为完成。
