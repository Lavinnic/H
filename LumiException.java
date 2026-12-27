// ============================================================

package com.lumi.common.error;

public class LumiException extends RuntimeException {

private final ErrorCode code;

public LumiException(ErrorCode code, String message) {
super(message);
this.code = code;
}

public LumiException(ErrorCode code, String message, Throwable cause) {
super(message, cause);
this.code = code;
}

public ErrorCode code() {
return code;
}
}


// ============================================================
