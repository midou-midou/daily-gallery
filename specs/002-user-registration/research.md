# 注册功能技术调研

日期：2026-11-10。面向后续实施与审阅；决策不是已运行结果。

## 1. 现状与宪章缺口

**Decision**：以现行宪章2.1.0为准，在apps/api迁移现有Dart API至Go/GORM，并补上Docker交付后实现注册；Flutter客户端与现有API路径保留。

**Rationale**：实际存在apps/api/pubspec.yaml、Shelf app.dart与Dart workspace编译器；未发现go.mod或Dockerfile。不能直接延续旧计划而宣称符合Go要求。当前Git为main，pnpm11.3.0、Node24.22.2、Flutter版本文件3.47.0，Go命令实际为1.26.5。规划Go基线1.27.3（需实施时安装固定），不冒充本机已升级。

**Alternatives considered**：在Dart后端加注册违宪；另部署Go注册服务却保持正式Dart业务服务不能解决整体缺口。选择同一个API原位迁移，不新增微服务。迁移须覆盖现有space/invite/sharing/attempt/photo/map/media/cleanup路由与锁顺序、响应兼容和数据，不重做照片业务。

来源：[Go发布](https://go.dev/dl/)、[GORM事务](https://gorm.io/docs/transactions.html)、[GORM上下文](https://gorm.io/docs/context.html)。

## 2. 密码策略与身份提供方

**Decision**：用户已确认至少15个Unicode码点且UTF-8≤72字节，不裁剪/归一化；继续Supabase持有密码hash，不在应用表保存密码。Go校验rune数及UTF-8字节数，Dart用runes与utf8.encode，不用String.length代替两者。

**Rationale**：Supabase当前密码检查使用Go len(password)>72，常规密码存储使用bcrypt。此前128码点不能直接兑现；不截断密码，不预哈希绕过，不引入另一套凭据系统。

**Alternatives considered**：自建Go Argon2凭据可保留128码点但用户未选；仅限制72个字符对多字节密码仍会失败。

来源：[Auth密码源码](https://raw.githubusercontent.com/supabase/auth/master/internal/api/password.go)、[密码安全](https://supabase.com/docs/guides/auth/password-security)。

## 3. 新建与重复注册不修改旧密码

**Decision**：公开Go POST /v1/auth/registrations负责权威校验和协调；仅对新的受控UUID调用Auth Admin createUser(email_confirm=false,password,user_metadata.display_name)。Auth生成hash，不直接SQL修改auth.users。重复邮箱（包含未验证账户）统一受理提示，绝不调用updateUser、普通signUp或upsert旧凭据。

注册邮件使用Auth resend(type=signup)，邮件模板展示Token；验证沿用SDK verifyOTP(type=email)，但注册页绝不通过signInWithOtp发注册邮件。既有已验证用户OTP登录保留；对未验证注册用户，新客户端登录入口转注册确认邮件，不能调用MagicLink。Go登录发码入口先核实身份验证状态，未知邮箱给通用提示，不自动建立账号。

**Rationale**：Auth普通signup可能修改未验证用户密码；MagicLink处理未验证带密码用户可能清空密码，shouldCreateUser=false只限制创建身份，不能解决这点。Admin create + resend signup避免上述修改路径。

**Alternatives considered**：直接SDK signUp无法满足FR-009/010；Admin create后signInWithOtp会丢密码。部署选择私有网络中的自托管Supabase Auth，外部SDK统一访问Go认证网关；阻断原始/signup、/admin与未验证身份的MagicLink路径，不向外公开底层Auth端口。仅切客户端入口无法防止旧客户端绕行，网关的所有白名单路径必须做回归。

来源：[Admin createUser](https://supabase.com/docs/reference/javascript/auth-admin-createuser)、[signup源码](https://raw.githubusercontent.com/supabase/auth/master/internal/api/signup.go)、[MagicLink源码](https://raw.githubusercontent.com/supabase/auth/master/internal/api/magic_link.go)、[resend源码](https://raw.githubusercontent.com/supabase/auth/master/internal/api/resend.go)。源码master仅用于识别风险；实施必须记录Supabase CLI实际启动Auth镜像版本/摘要并重复验证，不将master视作部署版本。

### 公共认证网关的确定边界

Go服务对外兼容 `/auth/v1/verify`、`/auth/v1/token`（仅refresh_token）、`/auth/v1/logout`、`/auth/v1/user`（只读）、`/auth/v1/settings` 和JWKS读取；转发时只使用公开apikey和请求者Bearer，不注入管理员凭据。密码grant仅在隔离集成测试中直连内部Auth，不向生产客户端开放。

`POST /auth/v1/otp`由Go接管，复用login-code逻辑：已验证身份可调用内部OTP；未验证身份只resend signup；未知邮箱不创建用户，三者统一提示。公开`/signup`、原生`/resend`、用户更新、Admin和未列路径默认拒绝；Go注册服务使用仅私网可达的独立Admin地址。旧SDK和旧客户端即使调用相同OTP路径也受控制。自托管Auth部署与原有public key/issuer/域名迁移必须在环境清单中明确，旧session兼容或要求重新登录，不更换用户UUID。

本地Auth CLI端口只绑定测试宿主/受控网络，容器与设备使用Go公共网关地址；生产直接暴露Supabase Auth地址不符合此方案。生产Auth采用自托管私网而不是可绕过网关的公开托管Auth地址；身份数据与密钥迁移是上线前置，不默认为已迁移。

## 4. 跨服务一致性与资料保留

**Decision**：GORM持久RegistrationIntent协调外部Auth调用；email_key唯一，create的目标user_id在调用前生成并保存；超时先以Admin GET user_id恢复，确认邮箱/服务器app_metadata.registration_id匹配才继续，不用普通signup重试。现有email若与目标UUID不同则不接管。新资料按users.id insert-on-conflict-do-nothing，username来自首次有效intent，不允许重复注册覆盖。

**Rationale**：Auth和应用数据库不共享分布式事务，必须有可恢复状态。现有UserDirectory.ensureUser每请求覆盖display_name会毁掉用户名，Go迁移必须改为缺失才插入；注册身份资料未ready时业务中间件返回PROFILE_PENDING，不允许进入空间。已存在的users行保留旧显示名与身份。

**Alternatives considered**：先创建身份后无记录写资料会留下孤立身份；使用邮箱合并已存在用户可串号；每请求用user_metadata覆盖资料不符合FR-009。

## 5. 统一校验、隐私及表单

**Decision**：Dart domain与Go validator分别实现规则，共享contracts/validation-cases.json格式及一致性测试；username按grapheme cluster，采用Dart characters与Go uniseg并以Unicode15.0.0/Emoji15.0完整测试和共同属性表约束；不可见字符采用validation.md确定算法，而非渲染判断。空白使用同一Unicode White_Space表；控制字符统一为Unicode Cc，非法UTF-8/未配对代理拒绝。密码空格原样保留，不做Unicode规范化。

首屏不报错，失焦标touched、提交标all touched，之后即时校验；密码变化重校确认密码。Form/FocusNode/Semantics/AutofillGroup与滚动表单，分别切换两个密码可见性。页面dispose清空controllers，不写日志或持久状态；Dart/Go不可承诺GC字符串物理即时擦除。

**Rationale**：避免UTF-16长度、Go rune数与字形簇混用；用户名Emoji组合不应被拆计。客户端确认密码与服务端确认一致，确认值只转瞬用于验证，不传Auth或存储。

**Alternatives considered**：单独正则或UTF-16长度无法满足全部边界；禁止粘贴无需求依据。

来源：[characters](https://pub.dev/packages/characters)、[uniseg](https://pkg.go.dev/github.com/rivo/uniseg)。

### 数据库与恢复补充决策

新用户名2–30字形不等于现有users.display_name的80码点CHECK，必须版本化放宽到非空text且保留旧值；Go校验新注册完整规则，禁止截断。确认页始终向所有用户提供返回重填的相同入口，同key请求必须恢复原intent而非仅重放202；未创建时使用本次重新输入的密码，已创建时绝不改密。前置code_service由网关和后续HTTP路由共用，注册特有表不成为前置依赖。

Unicode版本依据：[Unicode15.0.0属性](https://www.unicode.org/Public/15.0.0/ucd/DerivedCoreProperties.txt)、[Emoji15.0 ZWJ序列](https://www.unicode.org/Public/emoji/15.0/emoji-zwj-sequences.txt)。完整数据来源及校验和在实施的manifest固定。

## 6. 容器、枚举防护与验证

**Decision**：Go net/http+GORM PostgreSQL；多阶段Docker非root运行；构建与容器测试接入原Makefile/pnpm。注册验证接口请求体≤8KiB、账户/IP限流；所有合法邮箱统一202及相同形状的opaque receipt，无user_id/exists字段。receipt关联是否可执行只在服务端记录，不返回重复邮箱分支。错误日志禁止body、密码、确认密码、OTP和receipt。

Auth管理员调用与重发超过请求预算时返回202处理中，后续用receipt状态查看通用结果；只在状态可确定时报告全局依赖故障，不用“邮箱已存在”错误或状态差异泄露账户。受控轮询不能无限占用连接。

**Rationale**：接口响应不应成为查号工具；已有账户也走相同受理/重发阶段，注册页提示不宣称已验证。端到端测量时间侧信道与provider错误映射，不能只对比JSON。

**Alternatives considered**：直接回显Auth异常会泄露存在性或配置；将body写入持久任务为后台重试违反FR-013。

来源：[Docker多阶段构建](https://docs.docker.com/build/building/multi-stage/)。

## 研究完成条件

用户已解决密码策略冲突，无剩余设计澄清。Go迁移、Auth锁版本Admin-create/resend/verify兼容、邮件确认开关、幂等崩溃恢复与Unicode跨语言一致性均为必须验证的实施门禁，不是已运行通过。
