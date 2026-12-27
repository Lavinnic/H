// ============================================================

package com.lumi.common.web;

import org.slf4j.MDC;

public final class TraceId {

public static final String HEADER = "X-Trace-Id";
public static final String MDC_KEY = "traceId";

private TraceId() {
}

public static String current() {
String value = MDC.get(MDC_KEY);

return value == null
? "unknown"
: value;
}
}


// ============================================================
