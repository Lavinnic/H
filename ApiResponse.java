// ============================================================

package com.lumi.common.web;

import java.time.Instant;

public record ApiResponse<T>(
boolean success,
T data,
ApiError error,
Instant timestamp,
String traceId
) {

public static <T> ApiResponse<T> success(
T data,
String traceId
) {
return new ApiResponse<>(
true,
data,
null,
Instant.now(),
traceId
);
}

public static <T> ApiResponse<T> failure(
ApiError error,
String traceId
) {
return new ApiResponse<>(
false,
null,
error,
Instant.now(),
traceId
);
}
}


// ============================================================
