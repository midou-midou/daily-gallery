String photoExpiryLabel(Duration remaining) {
  if (remaining <= Duration.zero) return '已到期';
  if (remaining.inDays >= 1) return '还剩 ${remaining.inDays} 天';
  if (remaining.inHours >= 12) return '还剩半天';
  if (remaining.inHours >= 1) return '还剩 ${remaining.inHours} 小时';
  if (remaining.inMinutes >= 1) return '还剩 ${remaining.inMinutes} 分钟';
  return '马上过期';
}
