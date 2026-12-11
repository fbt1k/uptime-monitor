package io.github.fbt1k.monitor.service;


import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import io.github.fbt1k.monitor.model.DowntimePeriod;
import io.github.fbt1k.monitor.model.MonitoredApp;
import io.github.fbt1k.monitor.repo.DowntimePeriodRepository;
import io.github.fbt1k.monitor.repo.MonitoredAppRepository;
import io.github.fbt1k.monitor.web.dto.AppDowntimes;
import io.github.fbt1k.monitor.web.dto.DowntimeInterval;
import io.github.fbt1k.monitor.web.dto.UptimeStats;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.util.List;

@Service
public class StatsService {

    private final MonitoredAppRepository apps;
    private final DowntimePeriodRepository downtimes;

    public StatsService(MonitoredAppRepository apps, DowntimePeriodRepository downtimes) {
        this.apps = apps;
        this.downtimes = downtimes;
    }

    /** Процент доступности = (общее время - время недоступности) / общее время * 100. */
    public List<UptimeStats> uptime(Instant from, Instant to, Long appId) {
        Instant end = normalizeTo(from, to);
        return selectApps(appId).stream().map(app -> {
            Instant start = from.isBefore(app.getCreatedAt()) ? app.getCreatedAt() : from;
            if (!start.isBefore(end)) {
                return new UptimeStats(app.getId(), app.getName(), from, end, null, 0L);
            }
            long total = Duration.between(start, end).getSeconds();
            long down = downtimes.findOverlapping(app.getId(), start, end).stream()
                    .mapToLong(d -> overlapSeconds(d, start, end)).sum();
            double pct = total == 0 ? 100.0 : (double) (total - down) / total * 100.0;
            BigDecimal rounded = BigDecimal.valueOf(pct).setScale(3, RoundingMode.HALF_UP);
            return new UptimeStats(app.getId(), app.getName(), start, end, rounded, down);
        }).toList();
    }

    public List<AppDowntimes> downtimes(Instant from, Instant to, Long appId) {
        Instant end = normalizeTo(from, to);
        return selectApps(appId).stream().map(app -> {
            List<DowntimeInterval> list = downtimes.findOverlapping(app.getId(), from, end).stream()
                    .map(d -> toInterval(d, from, end)).toList();
            return new AppDowntimes(app.getId(), app.getName(), list);
        }).toList();
    }

    private List<MonitoredApp> selectApps(Long appId) {
        if (appId == null) return apps.findAll();
        MonitoredApp app = apps.findById(appId).orElseThrow(
                () -> new ResponseStatusException(HttpStatus.NOT_FOUND, "App not found: " + appId));
        return List.of(app);
    }

    private static Instant normalizeTo(Instant from, Instant to) {
        if (!from.isBefore(to)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "'from' must be earlier than 'to'");
        }
        Instant now = Instant.now();
        return to.isAfter(now) ? now : to;
    }

    private static Instant effectiveEnd(DowntimePeriod d, Instant windowEnd) {
        return d.getEndedAt() == null || d.getEndedAt().isAfter(windowEnd) ? windowEnd : d.getEndedAt();
    }

    private static long overlapSeconds(DowntimePeriod d, Instant from, Instant to) {
        Instant s = d.getStartedAt().isBefore(from) ? from : d.getStartedAt();
        Instant e = effectiveEnd(d, to);
        return e.isAfter(s) ? Duration.between(s, e).getSeconds() : 0;
    }

    private static DowntimeInterval toInterval(DowntimePeriod d, Instant from, Instant to) {
        Instant s = d.getStartedAt().isBefore(from) ? from : d.getStartedAt();
        Instant e = effectiveEnd(d, to);
        return new DowntimeInterval(s, e, d.getReason(), Math.max(0, Duration.between(s, e).getSeconds()),
                d.getEndedAt() == null);
    }
}

