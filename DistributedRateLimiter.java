package com.lumi.resilience;

import lombok.RequiredArgsConstructor;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;

import java.time.Duration;

@Component
@RequiredArgsConstructor
public class DistributedRateLimiter {

private final StringRedisTemplate redis;

public boolean allow(
String key,
long limit,
Duration window
) {
String redisKey =
"lumi:rl:" + key;

Long count =
redis.opsForValue().increment(redisKey);

if (count == null) {
return false;
}

if (count == 1) {
redis.expire(
redisKey,
window
);
}

return count <= limit;
}
}
