package io.github.fbt1k.monitor.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import io.github.fbt1k.monitor.model.*;
import io.github.fbt1k.monitor.repo.DowntimePeriodRepository;
import io.github.fbt1k.monitor.repo.HealthCheckRepository;
import io.github.fbt1k.monitor.repo.MonitoredAppRepository;

import java.time.Instant;

/** Периодический опрос всех включённых приложений (cron задаётся в application.yml). */
@Service
public class HealthPollerService {

    private static final Logger log = LoggerFactory.getLogger(HealthPollerService.class);

    private final MonitoredAppRepository apps;
    private final HealthCheckRepository checks;
    private final DowntimePeriodRepository downtimes;
    private final HealthProbe probe;

    public HealthPollerService(MonitoredAppRepository apps, HealthCheckRepository checks,
                               DowntimePeriodRepository downtimes, HealthProbe probe) {
        this.apps = apps;
        this.checks = checks;
        this.downtimes = downtimes;
        this.probe = probe;
    }

    @Scheduled(cron = "${monitor.cron:0 * * * * *}")
    public void pollAll() {
        for (MonitoredApp app : apps.findByEnabledTrue()) {
            try {
                pollOne(app);
            } catch (RuntimeException e) {
                log.error("Polling failed for app {}", app.getName(), e);
            }
        }
    }

    void pollOne(MonitoredApp app) {
        Instant now = Instant.now();
        ProbeResult r = probe.probe(app.getHealthUrl());
        checks.save(new HealthCheck(app, now, r.status(), r.httpCode(), r.responseTimeMs(),
                r.reason(), r.message()));
        log.info("{} -> {} ({} ms){}", app.getName(), r.status(), r.responseTimeMs(),
                r.reason() == null ? "" : " reason=" + r.reason());

        var open = downtimes.findFirstByAppIdAndEndedAtIsNull(app.getId());
        if (r.status() == CheckStatus.UP) {
            open.ifPresent(d -> {
                d.setEndedAt(now);
                downtimes.save(d);
            });
        } else if (open.isEmpty()) {
            downtimes.save(new DowntimePeriod(app, now, r.reason()));
        }
    }
}