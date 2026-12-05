# 数据模型与状态机

日期：2026-10-29。时间统一为服务端 UTC timestamptz，所有标识为 UUID，坐标使用 WGS84。客户端不能指定发布时间或到期时间。

## 实体

| 实体 | 主要字段与约束 | 关系/保留 |
| --- | --- | --- |
| User | id=Auth subject, display_name, created_at | 作者与成员的稳定身份 |
| Space | id, name(1–80), owner_id, created_at | owner 同时具有 active membership |
| Membership | space_id, user_id, role(owner/member), status(active/left), joined_at, left_at | 复合主键；退出后保留原行，可幂等重新加入 |
| MemberShareState | space_id, user_id, mode(manual/automatic), paused, auto_location=false, revision, last_published_at?, last_source_fingerprint?, last_content_digest?, last_error? | 复合主键，长期保留，退出不删；首次默认 manual，无自动上传 |
| DeviceSourceSetting（本地） | user_id, space_id, device_id, album_ids[], permission_state, local_revision | 相簿 ID 不上传；本地来源改动也递增服务端设置 revision，使未完成尝试失效 |
| ShareAttempt | id, user_id, space_id, idempotency_key, settings_revision, source_mode, source_content_digest, status, object_key?, expected_checksum, created_at, expires_at, result_photo_id? | unique(user_id,space_id,idempotency_key)；临时对象最多保留 1h；result_photo_id 外键 ON DELETE SET NULL |
| Photo | id, space_id, author_id, mode, storage_key, thumb_key, width, height, bytes, published_at, expires_at, location_lat?, location_lng?, location_source?, version | expires_at=published_at+168h；坐标成对为空或有效；成功发布事务同时预建 DeletionJob，物理删除成功后删除 Photo 行 |
| Invitation | space_id, generation, token_hash, code_hash, secret_ciphertext, revoked_at?, created_at | 一个有效 generation；token 至少128位随机，code 10位无歧义大写字符；加密原值仅 owner 可取 |
| DeletionJob | id, photo_id?, object_keys[], eligible_at, attempts, status, last_error? | 发布事务预建（eligible_at=expires_at），photo_id 外键 ON DELETE SET NULL；到期及孤儿对象清理，直到物理删除成功；无媒体内容 |

last_source_fingerprint 是本设备 asset identity 的空间内不可逆摘要，用于本地快速排除。

跨设备使用 source-sha256-v1：客户端对照片原始资源文件的完整字节流（HEIC等在导出JPEG之前）计算SHA-256，以64位小写十六进制保存为source_content_digest。相同原文件跨设备值一致；编辑或重新编码成不同原文件视为不同资源，不使用模糊视觉相似判断。计算失败的资源本轮视为不可用并提示，不提交缺失摘要。

ShareAttempt记录本次source_content_digest；成功发布事务更新MemberShareState.last_content_digest，初次无历史为null，失败、换模式、退出和重加均不清空。仅本人GET sharing返回该值，其他成员及Photo DTO不得获取。客户端随机选择前排除匹配的候选，有其他资源时从剩余唯一asset集合等概率抽取；只有同一张可用图时允许重复。手动分享同样记录摘要，以供下一轮随机排除。摘要由客户端提供，用于用户选图逻辑，不是服务端信任或鉴权依据；服务端无法用已去元数据且转码的上传文件重算原文件摘要。传输checksum是另一字段，单独验证实际上传字节。

`packages/domain/lib/src/source_digest.dart` 固定算法、编码与测试向量；原始照片字节和元数据不为计算摘要而上传。摘要不写日志，保留于原有名额状态生命周期，不暴露对象key。

## 验证与索引

- active membership 才能读空间；owner 才能取/重置邀请；本人才能写分享设置和本人未到期照片位置。
- Photo.lat 范围 [-90,90]，lng [-180,180]；source 为 capture/manual，缺位置时三字段均为空。无效坐标返回 422。
- 默认媒体上限 20 MiB、解码上限 50MP，为防滥用的初始技术限制，界面明确告知；SC-006 使用 ≤10MB 样本。JPEG/PNG 上传，设备先转换 HEIC/静态资产；不可导出的素材提示重选。服务器根据内容解码验证而非信任扩展名。
- Photo(space_id,published_at DESC,id DESC) 用于稳定分页，expires_at 用于清理；地图使用 space_id+有效期+bbox，初期无需 PostGIS。
- share state 主键锁用于名额；Invitation(code_hash) 唯一；attempt 幂等唯一键。敏感秘密不进入日志。

## 发布流程

1. begin：成员检查、模式/revision/名额预检，返回 attempt ID；不预占24h名额。相同幂等键返回相同 attempt。
2. upload：通过 API PUT 二进制上传，检查大小/格式，像素规范化并去元数据，存私有临时对象和缩略图；仍不对成员可见。
3. complete：服务端检查规范化对象完整性，事务按 share-state → membership 固定顺序锁定；退出/改模式也采用该顺序。检查 active、当前 revision、自动 paused/mode、上次发布时间及 attempt 状态。
4. 成功时以数据库当前时间写 Photo/168h、更新 last_published_at、last_source_fingerprint、last_content_digest、attempt.result，并在同一事务写入 DeletionJob(object_keys, eligible_at=expires_at)；事务提交才可见。自动尝试完成前客户端必须复查本地权限；服务端不能远程验证设备权限，因此本地撤回事件必须取消并同步 revision。
5. 已完成 attempt 重试返回原 Photo；其他 attempt 竞争失败返回 NEXT_SHARE_NOT_READY，待清理对象不占名额。进程在存储与事务之间崩溃由孤儿扫描回收。

## 状态转换

- Sharing：manual ↔ automatic；automatic ↔ paused。revision 单调增加；不重置 last_published_at。manual 满足名额也必须等待确认。
- Attempt：created → uploaded → published；任一未发布状态可 → cancelled/failed/expired。published 为终态，重试不能重新计时。
- Photo：active（now<expires_at）→ expired（时间谓词，立即不可读）→ 对象删除成功即删除 Photo 行。Photo 不保存 status；deletion_pending 由 DeletionJob 状态表达，过期为时间谓词，不依赖 worker 先改状态。
- Membership：active → left → active。left 取消待上传任务且保留名额、历史照片；现有 owner 为维护空间不允许直接退出，返回 OWNER_CANNOT_LEAVE，首版无所有权转移入口。
- Invitation：active generation → revoked，重置时创建新 generation；旧码/旧链接均无效，现有成员保持 active。

## 七天清除与位置更新

到期查询、媒体网关、地图页均按 now < expires_at 过滤；发布事务已预建 DeletionJob，worker 每分钟领取 eligible_at<=now 的作业，使用 SKIP LOCKED 防重复，Storage 删除对象成功后删除 Photo 行并标记作业完成，故障重试；孤儿扫描只处理无作业引用的对象。逻辑拒读精确于边界，物理删除延迟必须监测。

位置 PATCH 使用 Photo.version 乐观并发；更新时间不能延长保留或消耗分享名额。照片与缩略图均无 GPS 元数据，位置只由显式字段返回。用户退出清空本客户端该空间的媒体状态与缓存；离线客户端不能获知其他设备刚发生的撤权，重新联网必须先校验成员身份再显示媒体，首版不提供离线照片库。
