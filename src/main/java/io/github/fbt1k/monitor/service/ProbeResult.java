package io.github.fbt1k.monitor.service;

import io.github.fbt1k.monitor.model.CheckStatus;
import io.github.fbt1k.monitor.model.FailureReason;
public record ProbeResult(CheckStatus status, Integer httpCode, long responseTimeMs,
                          FailureReason reason, String message) {
}
