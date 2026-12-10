package io.github.fbt1k.monitor.web.dto;

import java.time.Instant;

import io.github.fbt1k.monitor.model.MonitoredApp;

public record AppResponse(Long id, String name, String healthUrl, boolean enabled, Instant createdAt) {
    public static AppResponse of(MonitoredApp a) {
        return new AppResponse(a.getId(), a.getName(), a.getHealthUrl(), a.isEnabled(), a.getCreatedAt());
    }
}
