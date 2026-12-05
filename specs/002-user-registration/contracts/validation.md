# 跨语言校验契约 registration-v1

来源：[spec.md](../spec.md) FR-002。实施需创建仓库根contracts/registration/validation-cases.json，由Dart与Go测试读取，不能各自维护只覆盖常规样本的不同集合。

## 归一与计数

邮箱与username先按Unicode White_Space集合去边缘空白；两个密码不trim、不Unicode规范化，比较原始Unicode序列。传输必须是合法Unicode标量序列，Go拒绝非法UTF-8，Dart拒绝未配对代理。White_Space按固定表U+0009–000D/0020/0085/00A0/1680/2000–200A/2028/2029/202F/205F/3000，避免两语言trim差异。

邮箱使用ASCII，规范化身份键为完整地址小写，不删除点/加号；本地部分1–64、总长≤254，恰好一个@，点不在首尾且不连续，域名至少两个1–63标签、无首尾连字符、总≤253；允许本地符号集合照spec.md，不用宽松contains('@')。

username按扩展grapheme cluster计2–30，计数与字符属性固定为Unicode 15.0.0（UAX #29该版本），Emoji序列固定Emoji 15.0。逐个cluster按以下顺序判断：

1. cluster恰好为U+0020时允许作中间空格；边缘空白已按上述固定表移除。
2. cluster完整匹配Emoji 15.0的RGI Emoji序列时允许，包括其中的ZWJ、变体选择器和tag字符；必须精确匹配整串，不接受仅“包含Emoji”的任意序列。
3. 其余cluster只能包含General_Category L/M/N/P/S，且至少含一个L/N/P/S基础字符；出现Default_Ignorable_Code_Point或Cc/Cf/Zl/Zp/Zs/Co/Cn均拒绝。孤立组合标记、单独ZWJ/ZWNJ、零宽空格、BOM、双向控制和单独变体选择器均拒绝。禁止根据当前设备能否绘制来判断。

规则数据采用Unicode 15.0.0的UnicodeData/DerivedCoreProperties/GraphemeBreakProperty及Emoji 15.0的emoji-data/emoji-sequences/emoji-zwj-sequences，固定来源版本并在实施时记录SHA-256。Dart characters与Go uniseg只有在该版本完整GraphemeBreakTest及共同样例均一致时才能直接使用；不一致则以同一版本生成属性表和分段适配器，不能通过截断或放宽某一端规则解决。Unicode升级必须同时更新规则版本、两语言适配器与全套样例。

新注册姓名持久化使用text，不额外施加旧数据库80码点上限；30个复杂Emoji即使超过80码点也应被完整保存。请求整体仍受8KiB传输限制，不能把传输限制伪装为用户名长度校验。

密码至少15个Unicode码点且UTF-8≤72字节，禁止Cc，其余空格/Unicode允许，不强制组成；确认非空且逐序列一致。长度与控制字符错误不能回显内容。72字节完整边界有效，73字节无效；中文“中”×24=72字节有效，×25=75字节无效；ASCII14无效、15有效，ASCII72有效、73无效。15个四字节emoji=60字节有效，19个=76字节无效。

## 请求错误与字段错误边界

传输层非法UTF-8、JSON未配对代理、重复键、未知字段或非字符串类型返回400 INVALID_REQUEST；可正确解码但违反字段规则（包括合法编码的Cc/用户名不可见字符）返回422 VALIDATION_FAILED。8KiB超限返回413 REQUEST_TOO_LARGE。两端测试分类相同，不能把所有Unicode错误断言为422。

## 字段错误码

email: REQUIRED / INVALID_EMAIL / EMAIL_TOO_LONG；username: REQUIRED / USERNAME_LENGTH / INVALID_USERNAME；password: REQUIRED / PASSWORD_TOO_SHORT / PASSWORD_TOO_LONG / INVALID_PASSWORD；password_confirmation: REQUIRED / PASSWORD_MISMATCH。逐字段返回，错误优先级为空→格式/控制→长度→匹配；UI中文文本取规格，错误仅为字段名+码+说明。

## 表单状态

pristine不显示错误；blur标touched；submit所有touched并focus首错，非法时零HTTP；已touched字段编辑后≤300ms更新，原密码变更重新校验已编辑confirmation。两个隐藏开关独立。提交只一项在途，取消/离开销毁密码，去确认页前清空。unknown允许同幂等键重试，不自动补填密码或把202当session。确认页始终展示“未收到邮件？重发或返回填写继续提交”，不以某邮箱是否存在决定入口；返回时可带回email/username和幂等键/receipt，密码及确认密码必须重填。修改email/username时生成新幂等键，不改时沿用原键；继续提交必须重新运行完整协调服务，而不只是重放回执，详见registration-api.md。

## 共同样例形状与必测集合

validation-cases.json每项含id、inputs、normalized_email/username（仅非敏感测试样本）、expected_field_codes、valid；只用合成密码，不用实际凭据。包含每个邮箱标签/本地长度边界、连续点/加号/大小写/Unicode地址拒绝、中文/Emoji/组合音标用户名1/2/30/31、空白表、Cc、密码字节/码点边界及确认修改。测试既验证相同错误也验证无效输入零Auth调用，应用服务为权威。
