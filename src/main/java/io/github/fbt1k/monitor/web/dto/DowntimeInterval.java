package io.github.fbt1k.monitor.web.dto;

import  java.time.Instant;

import io.github.fbt1k.monitor.model.FailureReason;

public record DowntimeInterval(Instant from, Instant to, FailureReason reason,
                               long durationSeconds, boolean ongoing) {
}